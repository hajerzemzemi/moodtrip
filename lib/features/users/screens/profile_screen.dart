import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../../../screens/surprise_screen.dart';
import '../logic/validators.dart';
import '../models/user_models.dart';
import '../widgets/async_action.dart';
import '../widgets/mood_picker.dart';
import '../widgets/preference_fields.dart';
import 'mood_history_screen.dart';
import 'theme_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with AsyncAction {
  final _form = GlobalKey<FormState>();
  late final SessionController _session = context.read<SessionController>();
  late final _name = TextEditingController(text: _session.user?.name);
  late UserPreference _draft = _session.preference;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? true)) return;
    FocusScope.of(context).unfocus();
    final ok = await run(
      () => _session.updateProfile(
        name: _name.text,
        // Le thème est enregistré à part, dès qu'il est choisi.
        preference: _draft.copyWith(theme: _session.preference.theme),
      ),
    );
    if (ok && mounted) showMessage(context, 'Modifications enregistrées.');
  }

  Future<void> _changeEmail() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(
        title: "Modifier l'e-mail",
        message: 'Vous vous connecterez ensuite avec la nouvelle adresse.',
        action: 'Modifier',
        askEmail: true,
        onConfirm: _session.changeEmail,
      ),
    );
    if (changed == true && mounted) showMessage(context, 'E-mail modifié.');
  }

  Future<void> _showCredits() async {
    final text = await rootBundle.loadString('assets/images/credits.txt');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Crédits photos'),
        scrollable: true,
        content: Text(text, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Future<void> _deleteAccount() => showDialog<bool>(
    context: context,
    builder: (_) => _PasswordDialog(
      title: 'Supprimer mon compte ?',
      message:
          'Votre profil, vos moods, vos réservations et vos itinéraires seront '
          'supprimés définitivement.',
      action: 'Supprimer',
      isDestructive: true,
      onConfirm: (_, password) => _session.deleteAccount(password),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionController>().user;
    if (user == null) return const SizedBox.shrink(); // déconnexion en cours
    return MoodScaffold(
      eyebrow: user.name,
      title: 'Votre petit univers',
      trailing: IconButton.filled(
        tooltip: 'Thème',
        style: IconButton.styleFrom(
          backgroundColor: context.colors.card,
          foregroundColor: context.colors.ink,
        ),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ThemeScreen()),
        ),
        icon: const Icon(Icons.palette_outlined),
      ),
      children: [
        Form(
          key: _form,
          child: TextFormField(
            controller: _name,
            validator: Validators.name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Prénom et nom',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(user.email, overflow: TextOverflow.ellipsis),
            ),
            TextButton(
              onPressed: _changeEmail,
              child: const Text("Modifier l'e-mail"),
            ),
          ],
        ),
        const SectionTitle('Vos préférences'),
        MoodPicker(
          compact: true,
          selected: _draft.moods,
          onChanged: (moods) =>
              setState(() => _draft = _draft.copyWith(moods: moods)),
        ),
        const SectionTitle('Budget par jour'),
        BudgetSelector(
          value: _draft.budget,
          onChanged: (budget) =>
              setState(() => _draft = _draft.copyWith(budget: budget)),
        ),
        const SizedBox(height: 20),
        if (error != null) ...[
          Notice(error!, isError: true),
          const SizedBox(height: 12),
        ],
        BusyButton(
          label: 'Enregistrer les modifications',
          busy: busy,
          onPressed: _save,
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Historique des moods'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const MoodHistoryScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.favorite_border),
                title: const Text('Mon carnet'),
                subtitle: const Text('Surprises, excursions et réservations'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const CarnetScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_outlined),
                title: const Text('Crédits photos'),
                onTap: _showCredits,
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Se déconnecter'),
                onTap: () => run(_session.signOut),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Supprimer mon compte'),
                textColor: Theme.of(context).colorScheme.error,
                iconColor: Theme.of(context).colorScheme.error,
                onTap: _deleteAccount,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Demande le mot de passe avant une opération sensible.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({
    required this.title,
    required this.message,
    required this.action,
    required this.onConfirm,
    this.askEmail = false,
    this.isDestructive = false,
  });
  final String title;
  final String message;
  final String action;
  final bool askEmail;
  final bool isDestructive;
  final Future<void> Function(String email, String password) onConfirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> with AsyncAction {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    if (await run(() => widget.onConfirm(_email.text, _password.text))) {
      if (navigator.mounted) navigator.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          if (widget.askEmail) ...[
            TextFormField(
              controller: _email,
              validator: Validators.email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Nouvelle adresse'),
            ),
            const SizedBox(height: 12),
          ],
          PasswordField(controller: _password, validator: Validators.required),
          if (error != null) ...[
            const SizedBox(height: 12),
            Notice(error!, isError: true),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          backgroundColor: widget.isDestructive
              ? Theme.of(context).colorScheme.error
              : null,
        ),
        onPressed: busy ? null : _confirm,
        child: Text(widget.action),
      ),
    ],
  );
}
