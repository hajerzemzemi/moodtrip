import 'package:flutter/material.dart';

import '../core/services.dart';
import '../core/ui.dart';

/// Module 1 — inscription / connexion.
class AuthScreen extends StatefulWidget {
  final bool register;
  const AuthScreen({super.key, this.register = false});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pwd = TextEditingController();
  late bool _register = widget.register;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = _register
        ? await Session.register(_name.text.trim(), _email.text.trim(), _pwd.text)
        : await Session.login(_email.text.trim(), _pwd.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, color: Palette.title, fontSize: 13)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(
        overline: _register ? 'Créer un compte' : 'Votre prochaine escapade',
        title: _register ? 'Bienvenue chez vous' : 'Heureux de vous revoir',
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 10, 20, 24), children: [
          if (!_register) HeroPhoto(Photos.elJem, height: 190),
          if (_register)
            const Text('Gardez vos coups de cœur et retrouvez vos escapades.',
                style: TextStyle(color: Palette.muted)),
          if (_register) ...[
            _label('Prénom'),
            TextFormField(
                controller: _name,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline)),
                validator: notEmpty),
          ],
          _label('Adresse e-mail'),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.mail_outline)),
            validator: (v) => (v == null || !v.contains('@')) ? 'E-mail invalide' : null,
          ),
          _label('Mot de passe'),
          TextFormField(
            controller: _pwd,
            obscureText: _hide,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide)),
              helperText: _register ? '6 caractères minimum' : null,
            ),
            validator: (v) => (v == null || v.length < 6) ? '6 caractères minimum' : null,
          ),
          if (_error != null) InfoBox(_error!, icon: Icons.error_outline, warn: true),
          const SizedBox(height: 18),
          FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_register ? 'Créer mon compte' : 'Se connecter')),
          TextButton(
            onPressed: () => setState(() {
              _register = !_register;
              _error = null;
            }),
            child: Text(_register ? 'Déjà inscrit ? Se connecter' : 'Nouveau ici ? Créer un compte'),
          ),
        ]),
      ),
    );
  }
}
