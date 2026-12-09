import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'account_session.dart';
import 'design.dart';

/// No persistent export cache; the user explicitly chooses whether to copy.
class PrivacyApi {
  PrivacyApi(
    this.client,
    this.token, {
    this.base = accountBase,
    this.check = AccountSession.checkEndpoints,
  });
  final http.Client client;
  final Future<String> Function() token;
  final String base;
  final void Function() check;
  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Object? data,
  }) async {
    check();
    final req = http.Request(method, Uri.parse('$base/api/v1/me/privacy/$path'))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer ${await token()}'
      ..headers['Accept'] = 'application/json';
    if (data != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(data);
    }
    final response = await (() async => http.Response.fromStream(
      await client.send(req),
    ))().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200)
      throw AccountFailure(
        'Privacy request returned HTTP ${response.statusCode}. Sign in again or retry.',
      );
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  Future<String> export() async {
    final data = await request('GET', 'export');
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<String> deletionStatus() async =>
      (await request('GET', 'deletion'))['status'] as String;
  Future<String> deleteAccount() async =>
      (await request(
            'POST',
            'deletion',
            data: {'confirmation': 'DELETE'},
          ))['status']
          as String;
}

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key, required this.session});
  final AccountSession session;
  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  final _client = http.Client();
  late final _api = PrivacyApi(_client, widget.session.accessToken);
  bool _busy = false, _uncertain = false;
  String _message = '';
  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      final json = await _api.export();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Your data export (JSON)'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Notice(
                    'This export contains private fitness data. Copy only on a trusted device. Clipboard content may be accessible to other apps. Clear it after saving to a secure location.',
                  ),
                  const SizedBox(height: 12),
                  SelectableText(json),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: json));
                if (c.mounted) {
                  Navigator.pop(c);
                  if (mounted)
                    setState(
                      () => _message =
                          'Export copied. Save securely and clear your clipboard.',
                    );
                }
              },
              child: const Text('Copy JSON'),
            ),
          ],
        ),
      );
    } on AccountFailure catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'Export unavailable. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final yes = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeleteConfirmation(),
    );
    if (!mounted || yes != true) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      final status = await _api.deleteAccount();
      if (!mounted) return;
      if (status == 'DELETING' || status == 'DELETED') {
        setState(() => _busy = false);
        Navigator.pop(context, 'DELETING');
        return;
      }
      setState(() {
        _uncertain = true;
        _message = 'Unexpected deletion status. Retry or check status.';
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _uncertain = true;
          _message =
              'Deletion result unknown. Check status or retry the same request.';
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _status() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final status = await _api.deletionStatus();
      if (!mounted) return;
      if (status == 'DELETING' || status == 'DELETED') {
        setState(() => _busy = false);
        Navigator.pop(context, 'DELETING');
        return;
      }
      setState(() {
        _uncertain = false;
        _message = 'Account status: $status';
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _message = 'Could not check status. Retry or sign in again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && !_uncertain,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Privacy & data'),
        automaticallyImplyLeading: !_busy && !_uncertain,
      ),
      body: SafeArea(
        child: PageBody(
          children: [
            const SectionTitle(
              'Your data, your choice',
              subtitle: 'Manage information stored by Formivaro.',
            ),
            const Panel(
              child: Notice(
                'Nutrition, workout, hydration and weight records are stored on the backend. Device health activity stays on your phone. Public food searches send search terms to USDA; optional meal photos are sent to Gemini only after confirmation. No ads or subscriptions.',
              ),
            ),
            FilledButton.icon(
              onPressed: _busy || _uncertain ? null : _export,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Export my data (JSON)'),
            ),
            const Notice(
              'The export includes stored application records, not Keycloak credentials, device health samples, or provider-held information.',
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Request account deletion'),
            ),
            const Notice(
              'Deletion permanently removes application fitness data and blocks access. Keycloak identity and backup/provider cleanup must be completed by the operator. This is a development workflow, not a completed production deletion service.',
            ),
            TextButton(
              onPressed: _busy ? null : _status,
              child: const Text('Check deletion status'),
            ),
            if (_uncertain)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.pop(context, 'UNKNOWN'),
                child: const Text(
                  'Return to sign-in without confirming deletion',
                ),
              ),
            if (_busy) const LinearProgressIndicator(),
            if (_message.isNotEmpty) Notice(_message),
          ],
        ),
      ),
    ),
  );
}

class _DeleteConfirmation extends StatefulWidget {
  const _DeleteConfirmation();
  @override
  State<_DeleteConfirmation> createState() => _DeleteConfirmationState();
}

class _DeleteConfirmationState extends State<_DeleteConfirmation> {
  String _text = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Permanently delete fitness data?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'All your Formivaro fitness records and meal templates will be removed and account access blocked. Export first if you want a copy. Keycloak cleanup is still pending. This cannot be undone.',
          ),
          TextField(
            onChanged: (v) => setState(() => _text = v),
            decoration: const InputDecoration(
              labelText: 'Type DELETE to confirm',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _text == 'DELETE'
            ? () => Navigator.pop(context, true)
            : null,
        child: const Text('Delete my fitness data'),
      ),
    ],
  );
}
