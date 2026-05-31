import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../utils/theme.dart';
import 'change_password_view.dart';

class SettingsView extends StatelessWidget {
  final VoidCallback onBack;

  const SettingsView({super.key, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final appState = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        elevation: 0,
        backgroundColor: scheme.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: onBack,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            // Appearance section
            const _SectionHeader(
              title: 'Appearance',
              icon: Icons.palette_outlined,
            ),
            _SettingsTile(
              title: 'Dark Mode',
              subtitle: appState.isDarkMode ? 'Enabled' : 'Disabled',
              icon: appState.isDarkMode
                  ? Icons.dark_mode_rounded
                  : Icons.light_mode_rounded,
              trailing: Switch(
                value: appState.isDarkMode,
                onChanged: (value) {
                  context.read<AppState>().toggleTheme();
                },
                activeThumbColor: AppTheme.primary,
              ),
            ),
            _SectionDivider(),

            // Notifications section
            const _SectionHeader(
              title: 'Notifications',
              icon: Icons.notifications_outlined,
            ),
            _SettingsTile(
              title: 'Local Lesson Reminders',
              subtitle: appState.lessonRemindersEnabled
                  ? 'Local reminders for unfinished lessons enabled'
                  : 'Unfinished lesson reminders disabled',
              icon: Icons.schedule_rounded,
              trailing: Switch(
                value: appState.lessonRemindersEnabled,
                onChanged: context.read<AppState>().setLessonRemindersEnabled,
                activeThumbColor: AppTheme.primary,
              ),
            ),
            _SettingsTile(
              title: 'Local Content Alerts',
              subtitle: appState.contentAlertsEnabled
                  ? 'Local alerts when lessons or languages are added'
                  : 'New lesson and language alerts disabled',
              icon: Icons.new_releases_rounded,
              trailing: Switch(
                value: appState.contentAlertsEnabled,
                onChanged: context.read<AppState>().setContentAlertsEnabled,
                activeThumbColor: AppTheme.primary,
              ),
            ),
            _SectionDivider(),

            // Learning section
            const _SectionHeader(
              title: 'Learning',
              icon: Icons.school_outlined,
            ),
            _SettingsTile(
              title: 'Code Execution Timeout',
              subtitle: '${appState.codeExecutionTimeout} seconds',
              icon: Icons.timer_outlined,
              onTap: () {
                _showTimeoutDialog(context);
              },
            ),
            _SettingsTile(
              title: 'Font Size',
              subtitle: _getFontSizeLabel(appState.fontSize),
              icon: Icons.text_fields_rounded,
              onTap: () {
                _showFontSizeDialog(context);
              },
            ),
            _SectionDivider(),

            // Security section
            const _SectionHeader(
              title: 'Security',
              icon: Icons.security_rounded,
            ),
            _SettingsTile(
              title: appState.canChangePassword
                  ? 'Change Password'
                  : 'Password Managed by Google',
              subtitle: appState.canChangePassword
                  ? 'Update your account password'
                  : 'Google sign-in accounts do not use an app password',
              icon: appState.canChangePassword
                  ? Icons.lock_outline_rounded
                  : Icons.g_mobiledata_rounded,
              onTap: () {
                _showChangePasswordDialog(context);
              },
            ),
            _SectionDivider(),

            // Danger zone
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    _showLogoutDialog(context);
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign Out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showTimeoutDialog(BuildContext context) {
    final state = context.read<AppState>();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Code Execution Timeout'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('15 seconds'),
              trailing: state.codeExecutionTimeout == 15
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                state.setCodeExecutionTimeout(15);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('30 seconds'),
              trailing: state.codeExecutionTimeout == 30
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                state.setCodeExecutionTimeout(30);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('60 seconds'),
              trailing: state.codeExecutionTimeout == 60
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                state.setCodeExecutionTimeout(60);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showFontSizeDialog(BuildContext context) {
    final state = context.read<AppState>();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Font Size'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Small (12)'),
              trailing: state.fontSize == 12.0 ? const Icon(Icons.check) : null,
              onTap: () {
                state.setFontSize(12.0);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('Medium (14)'),
              trailing: state.fontSize == 14.0 ? const Icon(Icons.check) : null,
              onTap: () {
                state.setFontSize(14.0);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('Large (16)'),
              trailing: state.fontSize == 16.0 ? const Icon(Icons.check) : null,
              onTap: () {
                state.setFontSize(16.0);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    if (!context.read<AppState>().canChangePassword) {
      _showPasswordProviderNotice(context);
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change Password'),
        content: ChangePasswordView(
          onCancel: () => Navigator.pop(dialogContext),
          onPasswordChanged: () {
            Navigator.pop(dialogContext);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Password updated.')));
          },
        ),
      ),
    );
  }

  void _showPasswordProviderNotice(BuildContext context) {
    final isGoogleAccount = context.read<AppState>().usesGoogleOnlySignIn;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Password Not Available'),
        content: Text(
          isGoogleAccount
              ? 'This account was created with Google sign-in, so Codify cannot change its password. Manage your password from your Google Account.'
              : 'This signed-in account does not support changing a password inside Codify.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text(
          'Are you sure you want to sign out? You can always sign back in later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              context.read<AppState>().signOut();
              Navigator.pop(context);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  String _getFontSizeLabel(double size) {
    if (size == 12.0) return 'Small (12)';
    if (size == 14.0) return 'Medium (14)';
    if (size == 16.0) return 'Large (16)';
    return 'Medium (14)';
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primary),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: AppTheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ] else
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: scheme.onSurface.withValues(alpha: 0.4),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Divider(
        height: 1,
        color: scheme.outlineVariant.withValues(alpha: 0.2),
        indent: 56,
      ),
    );
  }
}
