import 'package:material_ui/material_ui.dart';
import 'src/design.dart';
import 'src/preview_state.dart';
import 'src/screens.dart';
import 'src/account_screen.dart';

void main() => runApp(const FormivaroApp());

class FormivaroApp extends StatefulWidget {
  const FormivaroApp({super.key, this.previewOnly = false});
  final bool previewOnly;
  @override
  State<FormivaroApp> createState() => _FormivaroAppState();
}

class _FormivaroAppState extends State<FormivaroApp> {
  final state = PreviewState();
  @override
  void dispose() {
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => MaterialApp(
      title: 'Formivaro',
      debugShowCheckedModeBanner: false,
      theme: formivaroTheme(Brightness.light),
      darkTheme: formivaroTheme(Brightness.dark),
      themeMode: state.themeMode,
      // Phase 2A.3 authenticated root
      home: widget.previewOnly
          ? PreviewRoot(state: state)
          : AccountScreen(onThemeChanged: state.setTheme),
    ),
  );
}

class PreviewRoot extends StatelessWidget {
  const PreviewRoot({super.key, required this.state});
  final PreviewState state;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260),
    child: !state.started
        ? WelcomeScreen(key: const ValueKey('welcome'), state: state)
        : !state.onboardingComplete
        ? OnboardingScreen(key: const ValueKey('onboarding'), state: state)
        : FitnessShell(key: const ValueKey('fitness'), state: state),
  );
}
