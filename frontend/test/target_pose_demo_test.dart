// Renders the demo widget for every exercise (compact card and enlarged
// sheet) to catch layout overflows and painting errors.
import 'package:athletiq/features/biomechanics/exercise_config.dart';
import 'package:athletiq/features/biomechanics/exercise_rules.dart';
import 'package:athletiq/features/pose_detection/widgets/target_pose_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final type in ExerciseType.values) {
    testWidgets('$type demo renders (compact + sheet)', (tester) async {
      final rules = ExerciseRules.forType(type);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Builder(
            builder: (context) => Column(children: [
              TargetPoseDemo(
                poses: rules.poses,
                startLabel: rules.phaseLabels[0],
                peakLabel: rules.phaseLabels[2],
              ),
              ElevatedButton(
                onPressed: () => showTargetPoseDemoSheet(
                  context,
                  exerciseName: type.name,
                  poses: rules.poses,
                  startLabel: rules.phaseLabels[0],
                  peakLabel: rules.phaseLabels[2],
                  angleLabel: rules.signalLabel,
                  setupTip: rules.setupTip,
                  countingRule: 'rule',
                ),
                child: const Text('open'),
              ),
            ]),
          ),
        ),
      ));
      // Step through the whole animation loop.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 450));
      }
      await tester.tap(find.text('open'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 450));
      }
      expect(find.text('Got it'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
