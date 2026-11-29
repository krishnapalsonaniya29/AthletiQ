# 07 · Data Flow Diagrams

Notation (Gane–Sarson style, drawn as a flowchart): **external entity** = rectangle, **process** = circle, **data store** = cylinder, arrows = data flows.

## 7.1 DFD Level 0 (context diagram)

```mermaid
flowchart LR
    ATH[Athlete]
    CAM[Phone camera]
    CDN[Cloudinary CDN]

    SYS(("0<br/>AthletIQ<br/>System"))

    ATH -->|"credentials, profile data,<br/>exercise choice, target reps"| SYS
    CAM -->|"video frames"| SYS
    SYS -->|"live skeleton, rep count,<br/>form score, feedback"| ATH
    SYS -->|"summary, history,<br/>analytics, catalogue"| ATH
    CDN -->|"exercise images / GIFs"| SYS
```

## 7.2 DFD Level 1

```mermaid
flowchart LR
    ATH[Athlete]
    CAM[Phone camera]
    CDN[Cloudinary CDN]

    P1(("1.0<br/>Authenticate<br/>User"))
    P2(("2.0<br/>Manage<br/>Profile"))
    P3(("3.0<br/>Provide Exercise<br/>Catalogue"))
    P4(("4.0<br/>Analyse<br/>Workout<br/>(on-device)"))
    P5(("5.0<br/>Store<br/>Session"))
    P6(("6.0<br/>Generate<br/>Analytics"))

    D1[("D1 users")]
    D2[("D2 user_profiles")]
    D3[("D3 exercises")]
    D4[("D4 workout_sessions")]
    D5[("D5 session_metrics /<br/>session_feedback")]
    D6[("D6 device storage<br/>JWT + pending sessions")]

    ATH -->|"email, password"| P1
    P1 -->|"JWT"| D6
    P1 <-->|"user record / hash"| D1
    P1 -->|"empty profile"| D2
    P1 -->|"login result"| ATH

    ATH -->|"age, weight, height"| P2
    P2 <--> D2
    P2 <-->|"name"| D1
    P2 -->|"profile"| ATH

    ATH -->|"search text"| P3
    D3 -->|"exercise records"| P3
    CDN -->|"media"| P3
    P3 -->|"list, details, demo"| ATH
    P3 -->|"selected exercise"| P4

    ATH -->|"target reps"| P4
    CAM -->|"frames"| P4
    P4 -->|"live feedback, reps"| ATH
    P4 -->|"session summary"| P5

    P5 -->|"session"| D4
    P5 -->|"metrics, feedback"| D5
    P5 -.->|"if offline"| D6
    D6 -.->|"pending sessions"| P5

    D4 -->|"sessions"| P6
    D3 -->|"exercise names"| P6
    P6 -->|"history, totals, weekly,<br/>per-exercise stats"| ATH
```

## 7.3 DFD Level 2: Process 4.0 Analyse Workout

```mermaid
flowchart LR
    CAM[Phone camera]
    ATH[Athlete]

    P41(("4.1<br/>Capture &<br/>Detect Pose"))
    P42(("4.2<br/>Check Visibility<br/>& Framing"))
    P43(("4.3<br/>Measure &<br/>Smooth Angles"))
    P44(("4.4<br/>Validate Starting<br/>Posture"))
    P45(("4.5<br/>Count<br/>Repetitions"))
    P46(("4.6<br/>Score Technique<br/>& ROM"))
    P47(("4.7<br/>Select<br/>Feedback"))
    P48(("4.8<br/>Build Session<br/>Summary"))

    R1[("Rules + thresholds<br/>exercise_config / exercise_rules")]
    R2[("Reference poses<br/>target_pose")]
    R3[("Rep records &<br/>angle statistics (memory)")]

    CAM -->|"RGBA frames"| P41
    P41 -->|"33 image + 33 world landmarks"| P42
    R1 -->|"required landmarks"| P42
    P42 -->|"framing hint"| P47
    P42 -->|"reliable frame"| P43
    P43 -->|"smoothed angles"| P44
    R1 -->|"posture checks, 75 %, 1 s"| P44
    R2 -->|"ghost pose"| P44
    P44 -->|"checklist, posture score"| P47
    P44 -->|"validated"| P45
    P43 -->|"rep signal angle"| P45
    R1 -->|"FSM thresholds"| P45
    P45 -->|"rep event"| P46
    P43 -->|"angles"| P46
    R1 -->|"technique checks, ROM range"| P46
    P46 -->|"rep score, issues"| R3
    P46 -->|"failing checks"| P47
    P45 -->|"rep event"| P47
    P47 -->|"message, red joints, HUD"| ATH
    R3 -->|"reps, stats, issues"| P48
    P48 -->|"summary → 5.0"| OUT[ ]
    style OUT fill:none,stroke:none
```

## 7.4 DFD Level 2: Processes 5.0 Store Session and 6.0 Generate Analytics

```mermaid
flowchart LR
    APP[Mobile app]

    P51(("5.1<br/>Authenticate<br/>Request"))
    P52(("5.2<br/>Validate<br/>Payload"))
    P53(("5.3<br/>Persist Session<br/>+ children"))
    P61(("6.1<br/>Overview<br/>Totals"))
    P62(("6.2<br/>Weekly<br/>Buckets"))
    P63(("6.3<br/>Per-Exercise<br/>Aggregates"))
    P64(("6.4<br/>History /<br/>Today"))

    D1[("D1 users")]
    D3[("D3 exercises")]
    D4[("D4 workout_sessions")]
    D5[("D5 session_metrics /<br/>session_feedback")]

    APP -->|"JWT + session JSON"| P51
    D1 -->|"user exists"| P51
    P51 -->|"userId + body"| P52
    P52 -->|"400 errors"| APP
    P52 -->|"valid session"| P53
    D3 -->|"exercise exists"| P53
    P53 --> D4
    P53 --> D5
    P53 -->|"201 session"| APP

    APP -->|"JWT"| P61 & P62 & P63 & P64
    D4 --> P61 & P62 & P63 & P64
    D3 --> P63 & P64
    D5 --> P64
    P61 -->|"totalWorkouts, totalReps,<br/>avg accuracy, duration"| APP
    P62 -->|"7 days × workouts, reps, accuracy"| APP
    P63 -->|"sessions, reps, accuracy per exercise"| APP
    P64 -->|"session list"| APP
```
