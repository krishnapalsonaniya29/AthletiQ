# AthletIQ · Diagrams

All diagrams are written in **Mermaid** inside Markdown, so they stay in version control and match the code (class, method, table and endpoint names are the real ones).

| File | Diagrams |
|---|---|
| [01_ER_Diagram.md](./01_ER_Diagram.md) | Entity-relationship diagram (full attributes) + relationship summary |
| [02_Class_Diagrams.md](./02_Class_Diagrams.md) | Data models · Biomechanics engine · Pose detection · App layer (providers, repositories, services) · Backend modules |
| [03_Component_Diagram.md](./03_Component_Diagram.md) | System component diagram · Mobile app components · Backend components · Deployment diagram |
| [04_Use_Case_Diagram.md](./04_Use_Case_Diagram.md) | Main use-case diagram · Live workout use cases (include/extend) · Use-case descriptions |
| [05_Sequence_Diagrams.md](./05_Sequence_Diagrams.md) | Register · Login & auto-login · Browse & view exercise · Start camera · Live frame processing · Save session (online/offline) · Dashboard & analytics |
| [06_Activity_Diagrams.md](./06_Activity_Diagrams.md) | Complete workout · Per-frame analysis · Registration/login · Offline sync · Profile update |
| [07_DFD.md](./07_DFD.md) | DFD Level 0 (context) · Level 1 · Level 2 (workout analysis) · Level 2 (session storage & analytics) |
| [08_Flowcharts.md](./08_Flowcharts.md) | Overall system flow · JWT authentication · Request validation · Starting-posture validation · Rep scoring · Feedback priority · Seed script |
| [09_State_Diagrams.md](./09_State_Diagrams.md) | Repetition state machine · Workout stage · Validation status · Session status |

## How to view / export

- **VS Code**: install the *Markdown Preview Mermaid Support* extension, open a file and press `Ctrl+Shift+V`.
- **GitHub / GitLab**: Mermaid renders automatically.
- **For the report (PNG/SVG)**: paste a diagram's code (without the ```` ```mermaid ```` fence) into <https://mermaid.live> and use *Actions → Export PNG/SVG*. Use a white background and high resolution.
- **Mermaid CLI** (optional): `npx -p @mermaid-js/mermaid-cli mmdc -i 02_Class_Diagrams.md -o out.svg`.

## Notation notes

- Mermaid has no native use-case or DFD shapes, so they are drawn as flowcharts:
  - **Use case**: actor = circle, use case = rounded box, system boundary = box around the use cases.
  - **DFD**: external entity = rectangle, process = circle, data store = cylinder.
- Activity diagrams are flowcharts: rounded box = action, diamond = decision, circle = start/end.
