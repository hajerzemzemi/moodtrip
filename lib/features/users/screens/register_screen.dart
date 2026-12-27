import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../logic/validators.dart';
import '../models/user_models.dart';
import '../widgets/async_action.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.preference = const UserPreference()});
  final UserPreference preference;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with AsyncAction {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final session = context.read<SessionController>();
    final ok = await run(
      () => session.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        preference: widget.preference,
      ),
    );
    if (ok && mounted) Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => MoodScaffold(
    eyebrow: 'Créer un compte',
    title: 'Bienvenue chez vous',
    children: [
      const Text(
        'Gardez vos coups de cœur et retrouvez vos escapades.',
      ),
      const SizedBox(height: 20),
      Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              controller: _name,
              validator: Validators.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.givenName],
              decoration: const InputDecoration(
                labelText: 'Prénom',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 14),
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
              validator: Validators.newPassword,
              isNew: true,
              helper: '12 caractères · une majuscule · un chiffre',
            ),
          ],
        ),
      ),
      if (error != null) ...[
        const SizedBox(height: 16),
        Notice(error!, isError: true),
      ],
      const SizedBox(height: 20),
      BusyButton(label: 'Créer mon compte', busy: busy, onPressed: _submit),
      TextButton(
        onPressed: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        ),
        child: const Text('Déjà inscrit ? Se connecter'),
      ),
    ],
  );
}
