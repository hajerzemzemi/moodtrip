import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../logic/validators.dart';
import '../widgets/async_action.dart';
import 'onboarding_preferences_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with AsyncAction {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final session = context.read<SessionController>();
    final ok = await run(() => session.signIn(_email.text, _password.text));
    if (ok && mounted) Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => MoodScaffold(
    eyebrow: 'Votre prochaine escapade',
    title: 'Heureux de vous revoir',
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          'assets/images/login.jpg',
          height: 180,
          width: double.infinity,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(height: 20),
      Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              controller: _email,
              validator: Validators.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Adresse e-mail',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _password,
              validator: Validators.required,
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      if (error != null) ...[
        Notice(error!, isError: true),
        const SizedBox(height: 16),
      ],
      BusyButton(label: 'Se connecter', busy: busy, onPressed: _submit),
      TextButton(
        onPressed: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const OnboardingPreferencesScreen(),
          ),
        ),
        child: const Text('Nouveau ici ? Créer un compte'),
      ),
    ],
  );
}
