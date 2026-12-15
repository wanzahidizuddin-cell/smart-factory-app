import 'package:flutter/material.dart';
import 'package:smart_factory_qc/core/theme/app_colors.dart';
import 'package:smart_factory_qc/core/theme/app_theme.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/data/services/server_config.dart';

Future<String?> showServerSettingsDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => const ServerSettingsDialog(),
  );
}

class ServerSettingsDialog extends StatefulWidget {
  const ServerSettingsDialog({super.key});

  @override
  State<ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<ServerSettingsDialog> {
  late final TextEditingController _controller;
  String? _validationError;
  String? _testResult;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ApiService.baseUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _validationError = null;
      _testing = true;
      _testResult = null;
    });
    final result = await ApiService.testConnection(_controller.text);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = result.message;
    });
  }

  Future<void> _save() async {
    try {
      final saved = await ServerConfig.save(_controller.text);
      ApiService.setBaseUrl(saved);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on FormatException catch (error) {
      setState(() => _validationError = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canTest = !_testing;
    return AlertDialog(
      title: const Text('Server connection'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Current base URL', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.s4),
            Text(ApiService.baseUrl, style: AppTextStyles.mono),
            const SizedBox(height: AppSpacing.s12),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Server address',
                errorText: _validationError,
                helperText:
                    'Examples: host, host:port, or http://host:4000/api',
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            OutlinedButton.icon(
              onPressed: canTest ? _test : null,
              icon: _testing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering_rounded),
              label: const Text('Test connection'),
            ),
            if (_testResult != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                _testResult!,
                style: AppTextStyles.caption.copyWith(
                  color: _testResult!.startsWith('Connected')
                      ? AppColors.passedText
                      : AppColors.failedText,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _testing ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
