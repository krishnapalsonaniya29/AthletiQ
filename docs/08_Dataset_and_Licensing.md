# 08 · Data Sources & Licensing

## 1. Exercise Catalogue

The catalogue holds the **19 AI-tracked exercises**, defined by hand in `backend/prisma/seed.js`. Each record has a stable `datasetId` (e.g. `squat-001`), name, category, body part, target muscles, equipment, description, step-by-step instructions, difficulty, and image and GIF URLs.

An early design planned to import ~1,324 exercises from the open-source `exercises-dataset` repository (<https://github.com/hasaneyldrm/exercises-dataset>, MIT licence, media © Gym Visual). That plan was **dropped**. The app only lists exercises it can actually track, so the user is never offered an exercise with "AI" features that don't work. Exercise descriptions and instructions are written for this project.

## 2. Demonstration Media

- Every exercise has a still image and a demo GIF, uploaded to **Cloudinary** and referenced by full URL (`https://res.cloudinary.com/...`) in `exercises.image_path` / `gif_path`.
- No media files are bundled in the app or committed to the repository.
- The app also draws its own **animated stick-figure demo** for every exercise (`target_pose.dart`, `target_pose_painter.dart`), generated from joint angles. It needs no media at all.

> **Before submission:** record where each image/GIF came from (own recording, licensed stock, or a third-party site) and add the attribution or licence here and in the report. If any came from a copyrighted source such as Gym Visual, show the attribution in the app or replace the file.

## 3. AI Model

| Item | Source | Licence |
|---|---|---|
| `pose_landmarker_full.task` (BlazePose GHUM 3D, Full) | Google MediaPipe | Apache 2.0 |
| MediaPipe Tasks Vision SDK | Google | Apache 2.0 |

## 4. Training / Test Data

No model was trained in this project. MediaPipe's pre-trained model is used as is. The rep-counting and scoring logic is rule-based and was tested with **synthetic poses** generated from known joint angles (see [10 Testing Guide](./10_Testing_Guide.md)), plus live trials on a phone. No user video is recorded or stored.

## 5. Third-party Software

All main dependencies are open source: Flutter (BSD-3), Express (MIT), Prisma (Apache 2.0), PostgreSQL (PostgreSQL licence), fl_chart (MIT), provider (MIT), Zod (MIT), Helmet (MIT), jsonwebtoken (MIT), bcryptjs (MIT).
