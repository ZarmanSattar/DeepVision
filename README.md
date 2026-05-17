# DeepVision — AI Deepfake Detection App

> COMSATS University Islamabad | Mobile Application Development
> Group: Ali Zaib (FA23-BAI-004) & Zarman Sttar (FA23-BAI-053)

---

## Project Structure

```
deepvision/
├── deepvision_flutter/        ← Flutter mobile app (4 screens)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── theme/app_theme.dart
│   │   ├── models/detection_result.dart
│   │   ├── services/api_service.dart
│   │   └── screens/
│   │       ├── splash_screen.dart    ← Screen 1
│   │       ├── home_screen.dart      ← Screen 2
│   │       ├── result_screen.dart    ← Screen 3
│   │       └── history_screen.dart  ← Screen 4
│   ├── android/app/src/main/AndroidManifest.xml
│   └── pubspec.yaml
│
└── deepvision_backend/        ← Python Flask AI backend
    ├── app.py                 ← REST API server
    ├── train.py               ← Model training script
    └── requirements.txt
```

---

## Screens

| # | Screen | Description |
|---|--------|-------------|
| 1 | **Splash Screen** | Animated logo with loading bar, transitions to Home |
| 2 | **Home Screen** | Upload image from Gallery/Camera, trigger analysis |
| 3 | **Result Screen** | Fake %, confidence, Grad-CAM heatmap, artifacts, share |
| 4 | **History Screen** | All past analyses with stats (total / fake / real count) |

---

## Backend API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/health` | Server health check |
| POST | `/api/detect` | Analyze image for deepfake (multipart/form-data, field: `image`) |
| GET | `/api/history` | Get list of all past analyses |
| DELETE | `/api/history/clear` | Clear history |

### Sample `/api/detect` Response
```json
{
  "id": "uuid",
  "is_fake": true,
  "fake_score": 0.87,
  "real_score": 0.13,
  "confidence": "High",
  "verdict": "Likely Deepfake",
  "artifacts": ["Unnatural eye blending", "Inconsistent skin texture"],
  "heatmap_base64": "<base64 JPEG string>",
  "image_path": "photo.jpg",
  "timestamp": "2024-01-15T10:30:00"
}
```

---

## Setup Instructions

### 1. Backend Setup

```bash
cd deepvision_backend

# Create virtual environment
python -m venv venv
source venv/bin/activate        # Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# (Optional) Train the model on FaceForensics++ / Celeb-DF
# Place dataset at ./data/train/{real,fake}/ and ./data/val/{real,fake}/
python train.py --data_dir ./data --epochs 20

# Start server
python app.py
# Server runs at http://0.0.0.0:5000
```

> **Note:** Without `model_weights.pth`, the app runs with random weights (predictions are meaningless).
> Download a pretrained checkpoint or train with `train.py`.

---

### 2. Flutter App Setup

```bash
cd deepvision_flutter

# Install Flutter dependencies
flutter pub get

# Configure backend URL in lib/services/api_service.dart:
#   • Android Emulator → http://10.0.2.2:5000  (default)
#   • Real device (same WiFi) → http://YOUR_PC_IP:5000

# Run on emulator or device
flutter run

# Build APK
flutter build apk --release
```

---

## Model Architecture

```
Input Image (224×224×3)
        ↓
EfficientNet-B0 Backbone (pretrained ImageNet)
        ↓
GlobalAveragePooling
        ↓
Dropout(0.3) → Linear(1280→256) → ReLU → Dropout(0.2)
        ↓
Linear(256→2)   [real, fake]
        ↓
Softmax → Probability Scores
```

**Grad-CAM** is applied to the last convolutional block to generate attention heatmaps highlighting suspicious regions in the image.

---

## Technology Stack

| Layer | Technology |
|-------|-----------|
| Mobile Frontend | Flutter (Dart) |
| State Management | StatefulWidget |
| HTTP Client | `http` package |
| Image Picker | `image_picker` |
| Sharing | `share_plus` |
| Backend API | Python Flask |
| AI Framework | PyTorch |
| Model | EfficientNet-B0 |
| Explainability | Grad-CAM |
| Training Datasets | FaceForensics++, Celeb-DF |

---

## Future Enhancements (Roadmap)

- [ ] Real-time video deepfake detection (frame-by-frame)
- [ ] On-device inference with TensorFlow Lite (offline mode)
- [ ] Social media URL scanning
- [ ] Cloud analytics dashboard
- [ ] Browser extension integration
