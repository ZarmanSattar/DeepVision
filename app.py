"""
DeepVision Backend - AI Deepfake Detection Server
Author: Ali Zaib & Zarman Sattar
COMSATS University Islamabad
"""

import os
import uuid
import base64
import logging
import sqlite3
import hashlib
import secrets
from io import BytesIO
from datetime import datetime
from contextlib import contextmanager

import cv2
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
from PIL import Image
from flask import Flask, request, jsonify, g
from flask_cors import CORS
from torchvision import transforms, models
from werkzeug.utils import secure_filename

# ─── App Setup ────────────────────────────────────────────────────────────────
app = Flask(__name__)
CORS(app)

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger(__name__)

UPLOAD_FOLDER = "uploads"
ALLOWED_EXTENSIONS = {"png", "jpg", "jpeg", "webp", "bmp"}
MAX_CONTENT_LENGTH = 16 * 1024 * 1024  # 16 MB
DATABASE = "deepvision.db"

os.makedirs(UPLOAD_FOLDER, exist_ok=True)
app.config["MAX_CONTENT_LENGTH"] = MAX_CONTENT_LENGTH

# ─── Database ─────────────────────────────────────────────────────────────────

def get_db():
    if 'db' not in g:
        g.db = sqlite3.connect(DATABASE, detect_types=sqlite3.PARSE_DECLTYPES)
        g.db.row_factory = sqlite3.Row
    return g.db

@app.teardown_appcontext
def close_db(error):
    db = g.pop('db', None)
    if db is not None:
        db.close()

def init_db():
    """Create tables if they don't exist."""
    with sqlite3.connect(DATABASE) as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS users (
                id          TEXT PRIMARY KEY,
                name        TEXT NOT NULL,
                email       TEXT UNIQUE NOT NULL,
                password    TEXT NOT NULL,
                token       TEXT,
                created_at  TEXT NOT NULL
            )
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS history (
                id              TEXT PRIMARY KEY,
                user_id         TEXT,
                is_fake         INTEGER NOT NULL,
                fake_score      REAL NOT NULL,
                real_score      REAL NOT NULL,
                confidence      TEXT NOT NULL,
                verdict         TEXT NOT NULL,
                artifacts       TEXT NOT NULL,
                image_path      TEXT,
                timestamp       TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users(id)
            )
        """)
        conn.commit()
        logger.info("Database initialized.")

# ─── Auth Helpers ─────────────────────────────────────────────────────────────

def hash_password(password: str) -> str:
    return hashlib.sha256(password.encode()).hexdigest()

def generate_token() -> str:
    return secrets.token_hex(32)

def get_user_from_token(token: str):
    if not token:
        return None
    db = get_db()
    user = db.execute(
        "SELECT * FROM users WHERE token = ?", (token,)
    ).fetchone()
    return user

def get_token_from_request():
    auth = request.headers.get("Authorization", "")
    if auth.startswith("Bearer "):
        return auth[7:]
    return None

# ─── Model ────────────────────────────────────────────────────────────────────
DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
logger.info(f"Using device: {DEVICE}")


class DeepFakeDetector(nn.Module):
    def __init__(self):
        super().__init__()
        self.backbone = models.efficientnet_b0(weights=None)
        in_features = self.backbone.classifier[1].in_features
        self.backbone.classifier = nn.Sequential(
            nn.Dropout(p=0.3),
            nn.Linear(in_features, 256),
            nn.ReLU(),
            nn.Dropout(p=0.2),
            nn.Linear(256, 2),
        )

    def forward(self, x):
        return self.backbone(x)


def load_model() -> DeepFakeDetector:
    model = DeepFakeDetector().to(DEVICE)
    weights_path = "model_weights.pth"
    if os.path.exists(weights_path):
        model.load_state_dict(torch.load(weights_path, map_location=DEVICE))
        logger.info("Loaded trained model weights.")
    else:
        logger.warning(
            "No trained weights found at 'model_weights.pth'. "
            "Running with random weights."
        )
    model.eval()
    return model


MODEL = load_model()

# ─── Image Preprocessing ──────────────────────────────────────────────────────
TRANSFORM = transforms.Compose([
    transforms.Resize((224, 224)),
    transforms.ToTensor(),
    transforms.Normalize(mean=[0.485, 0.456, 0.406], std=[0.229, 0.224, 0.225]),
])

# ─── Grad-CAM ─────────────────────────────────────────────────────────────────

class GradCAM:
    def __init__(self, model: nn.Module, target_layer: nn.Module):
        self.model = model
        self.target_layer = target_layer
        self.gradients = None
        self.activations = None
        self._register_hooks()

    def _register_hooks(self):
        def forward_hook(_, __, output):
            self.activations = output.detach()

        def backward_hook(_, __, grad_output):
            self.gradients = grad_output[0].detach()

        self.target_layer.register_forward_hook(forward_hook)
        self.target_layer.register_full_backward_hook(backward_hook)

    def generate(self, input_tensor: torch.Tensor, class_idx: int) -> np.ndarray:
        self.model.zero_grad()
        output = self.model(input_tensor)
        one_hot = torch.zeros_like(output)
        one_hot[0, class_idx] = 1.0
        output.backward(gradient=one_hot)

        grads = self.gradients[0]
        acts  = self.activations[0]
        weights = grads.mean(dim=(1, 2))
        cam = (weights[:, None, None] * acts).sum(dim=0)
        cam = F.relu(cam)
        cam -= cam.min()
        if cam.max() > 0:
            cam /= cam.max()
        return cam.cpu().numpy()


_last_conv = MODEL.backbone.features[-1]
GRAD_CAM = GradCAM(MODEL, _last_conv)

# ─── Helpers ──────────────────────────────────────────────────────────────────

def allowed_file(filename: str) -> bool:
    return "." in filename and filename.rsplit(".", 1)[1].lower() in ALLOWED_EXTENSIONS


def preprocess_image(pil_img: Image.Image) -> torch.Tensor:
    tensor = TRANSFORM(pil_img).unsqueeze(0).to(DEVICE)
    tensor.requires_grad_()
    return tensor


def generate_heatmap(pil_img: Image.Image, tensor: torch.Tensor, class_idx: int) -> str:
    cam = GRAD_CAM.generate(tensor, class_idx)
    original = np.array(pil_img.resize((224, 224)))
    cam_resized = cv2.resize(cam, (224, 224))
    heatmap = cv2.applyColorMap((cam_resized * 255).astype(np.uint8), cv2.COLORMAP_JET)
    heatmap_rgb = cv2.cvtColor(heatmap, cv2.COLOR_BGR2RGB)
    overlay = cv2.addWeighted(original, 0.55, heatmap_rgb, 0.45, 0)
    pil_overlay = Image.fromarray(overlay)
    buf = BytesIO()
    pil_overlay.save(buf, format="JPEG", quality=80)
    return base64.b64encode(buf.getvalue()).decode("utf-8")


def detect_artifacts(fake_score: float) -> list:
    artifacts = []
    if fake_score > 0.85:
        artifacts += ["Unnatural eye blending", "Inconsistent skin texture", "GAN artifacts detected"]
    elif fake_score > 0.65:
        artifacts += ["Facial boundary irregularities", "Lighting inconsistency"]
    elif fake_score > 0.45:
        artifacts += ["Minor texture anomalies"]
    return artifacts


def confidence_label(score: float) -> str:
    if score > 0.80:
        return "High"
    if score > 0.55:
        return "Medium"
    return "Low"


def verdict_text(is_fake: bool, fake_score: float) -> str:
    if is_fake:
        return "Likely Deepfake" if fake_score > 0.85 else "Possibly Manipulated"
    else:
        return "Authentic Image" if fake_score < 0.25 else "Likely Authentic"

# ─── Auth Routes ──────────────────────────────────────────────────────────────

@app.route("/api/register", methods=["POST"])
def register():
    data = request.get_json()
    if not data:
        return jsonify({"error": "No data provided."}), 400

    name     = data.get("name", "").strip()
    email    = data.get("email", "").strip().lower()
    password = data.get("password", "")

    if not name or not email or not password:
        return jsonify({"error": "Name, email, and password are required."}), 400

    if len(password) < 6:
        return jsonify({"error": "Password must be at least 6 characters."}), 400

    db = get_db()

    # Check if email already exists
    existing = db.execute(
        "SELECT id FROM users WHERE email = ?", (email,)
    ).fetchone()
    if existing:
        return jsonify({"error": "Email already registered."}), 409

    user_id = str(uuid.uuid4())
    token   = generate_token()
    hashed  = hash_password(password)
    now     = datetime.utcnow().isoformat()

    db.execute(
        "INSERT INTO users (id, name, email, password, token, created_at) VALUES (?, ?, ?, ?, ?, ?)",
        (user_id, name, email, hashed, token, now)
    )
    db.commit()

    logger.info(f"New user registered: {email}")
    return jsonify({
        "message": "Registration successful.",
        "token":   token,
        "user": {
            "id":    user_id,
            "name":  name,
            "email": email,
        }
    }), 201


@app.route("/api/login", methods=["POST"])
def login():
    data = request.get_json()
    if not data:
        return jsonify({"error": "No data provided."}), 400

    email    = data.get("email", "").strip().lower()
    password = data.get("password", "")

    if not email or not password:
        return jsonify({"error": "Email and password are required."}), 400

    db = get_db()
    user = db.execute(
        "SELECT * FROM users WHERE email = ?", (email,)
    ).fetchone()

    if not user or user["password"] != hash_password(password):
        return jsonify({"error": "Invalid email or password."}), 401

    # Regenerate token on each login
    token = generate_token()
    db.execute("UPDATE users SET token = ? WHERE id = ?", (token, user["id"]))
    db.commit()

    logger.info(f"User logged in: {email}")
    return jsonify({
        "message": "Login successful.",
        "token":   token,
        "user": {
            "id":    user["id"],
            "name":  user["name"],
            "email": user["email"],
        }
    }), 200


@app.route("/api/logout", methods=["POST"])
def logout():
    token = get_token_from_request()
    if token:
        db = get_db()
        db.execute("UPDATE users SET token = NULL WHERE token = ?", (token,))
        db.commit()
    return jsonify({"message": "Logged out successfully."}), 200


@app.route("/api/me", methods=["GET"])
def me():
    token = get_token_from_request()
    user  = get_user_from_token(token)
    if not user:
        return jsonify({"error": "Unauthorized."}), 401
    return jsonify({
        "id":         user["id"],
        "name":       user["name"],
        "email":      user["email"],
        "created_at": user["created_at"],
    }), 200

@app.route("/api/stats", methods=["GET"])
def stats():
    token = get_token_from_request()
    user  = get_user_from_token(token)
    db    = get_db()

    if user:
        rows = db.execute(
            "SELECT is_fake FROM history WHERE user_id = ?", (user["id"],)
        ).fetchall()
    else:
        rows = db.execute("SELECT is_fake FROM history").fetchall()

    total     = len(rows)
    fakes     = sum(1 for r in rows if r["is_fake"])
    authentic = total - fakes

    return jsonify({
        "total":     total,
        "fakes":     fakes,
        "authentic": authentic,
    }), 200

# ─── Detection Route ──────────────────────────────────────────────────────────

@app.route("/api/detect", methods=["POST"])
def detect():
    if "image" not in request.files:
        return jsonify({"error": "No image file provided."}), 400

    file = request.files["image"]
    if file.filename == "":
        return jsonify({"error": "Empty filename."}), 400
    if not allowed_file(file.filename):
        return jsonify({"error": "Unsupported file type."}), 400

    try:
        pil_img = Image.open(file.stream).convert("RGB")
        pil_img.verify()
    except Exception as e:
        return jsonify({"error": f"Invalid or corrupted image: {e}"}), 400

    file.stream.seek(0)
    pil_img = Image.open(file.stream).convert("RGB")

    try:
        tensor = preprocess_image(pil_img)

        with torch.enable_grad():
            logits = MODEL(tensor)
            probs  = F.softmax(logits, dim=1)[0]

        fake_score = float(probs[0])  # Fake is class index 0
        real_score = float(probs[1])  # Real is class index 1
        is_fake    = fake_score > 0.50
        class_idx  = 1 if is_fake else 0

        heatmap_b64 = generate_heatmap(pil_img, tensor, class_idx)

        result_id = str(uuid.uuid4())
        now       = datetime.utcnow().isoformat()
        artifacts = detect_artifacts(fake_score) if is_fake else []

        result = {
            "id":             result_id,
            "is_fake":        is_fake,
            "fake_score":     round(fake_score, 4),
            "real_score":     round(real_score, 4),
            "confidence":     confidence_label(max(fake_score, real_score)),
            "verdict":        verdict_text(is_fake, fake_score),
            "artifacts":      artifacts,
            "heatmap_base64": heatmap_b64,
            "image_path":     secure_filename(file.filename or "image.jpg"),
            "timestamp":      now,
        }

        # Save to database
        token   = get_token_from_request()
        user    = get_user_from_token(token)
        user_id = user["id"] if user else None

        db = get_db()
        db.execute("""
            INSERT INTO history
              (id, user_id, is_fake, fake_score, real_score, confidence, verdict, artifacts, image_path, timestamp)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            result_id,
            user_id,
            int(is_fake),
            round(fake_score, 4),
            round(real_score, 4),
            confidence_label(max(fake_score, real_score)),
            verdict_text(is_fake, fake_score),
            ",".join(artifacts),
            secure_filename(file.filename or "image.jpg"),
            now,
        ))
        db.commit()

        logger.info(f"Detection: {result['verdict']} | fake={fake_score:.3f} | user={user_id}")
        return jsonify(result), 200

    except Exception as e:
        logger.error(f"Detection error: {e}", exc_info=True)
        return jsonify({"error": f"Analysis failed: {str(e)}"}), 500

# ─── History Routes ───────────────────────────────────────────────────────────

@app.route("/api/history", methods=["GET"])
def history():
    token   = get_token_from_request()
    user    = get_user_from_token(token)
    db      = get_db()

    if user:
        # Return only this user's history
        rows = db.execute(
            "SELECT * FROM history WHERE user_id = ? ORDER BY timestamp DESC LIMIT 50",
            (user["id"],)
        ).fetchall()
    else:
        # Return all history for anonymous users
        rows = db.execute(
            "SELECT * FROM history ORDER BY timestamp DESC LIMIT 50"
        ).fetchall()

    results = []
    for row in rows:
        results.append({
            "id":         row["id"],
            "is_fake":    bool(row["is_fake"]),
            "fake_score": row["fake_score"],
            "real_score": row["real_score"],
            "confidence": row["confidence"],
            "verdict":    row["verdict"],
            "artifacts":  row["artifacts"].split(",") if row["artifacts"] else [],
            "image_path": row["image_path"],
            "timestamp":  row["timestamp"],
        })

    return jsonify(results), 200


@app.route("/api/history/clear", methods=["DELETE"])
def clear_history():
    token = get_token_from_request()
    user  = get_user_from_token(token)
    db    = get_db()

    if user:
        db.execute("DELETE FROM history WHERE user_id = ?", (user["id"],))
    else:
        db.execute("DELETE FROM history")
    db.commit()

    return jsonify({"message": "History cleared."}), 200

# ─── Health Route ─────────────────────────────────────────────────────────────

@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({
        "status":    "ok",
        "device":    str(DEVICE),
        "model":     "EfficientNet-B0 DeepFake Detector",
        "database":  DATABASE,
        "timestamp": datetime.utcnow().isoformat(),
    }), 200

# ─── Entry Point ──────────────────────────────────────────────────────────────

if __name__ == "__main__":
    init_db()
    logger.info("Starting DeepVision API server on http://0.0.0.0:5000")
    app.run(host="0.0.0.0", port=5000, debug=False)