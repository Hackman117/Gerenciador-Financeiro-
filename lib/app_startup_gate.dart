import 'dart:async';

import 'package:flutter/material.dart';

/// Keeps a visible, recoverable UI on screen while local storage is opening.
class AppStartupGate extends StatefulWidget {
  const AppStartupGate({
    required this.initialize,
    required this.child,
    this.timeout = const Duration(seconds: 30),
    super.key,
  });

  final Future<void> Function() initialize;
  final Widget child;
  final Duration timeout;

  @override
  State<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<AppStartupGate> {
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _startInitialization();
  }

  void _startInitialization() {
    _initialization = widget.initialize().timeout(widget.timeout);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          return widget.child;
        }

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'FinaMind',
          home: Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: snapshot.hasError
                      ? _StartupFailure(onRetry: _retry)
                      : const _StartupProgress(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _retry() {
    setState(_startInitialization);
  }
}

class _StartupProgress extends StatelessWidget {
  const _StartupProgress();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircularProgressIndicator(),
      SizedBox(height: 20),
      Text('Iniciando o FinaMind...'),
      SizedBox(height: 8),
      Text(
        'Abrindo seus dados financeiros neste dispositivo.',
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        Icons.storage_rounded,
        size: 48,
        color: Theme.of(context).colorScheme.error,
      ),
      const SizedBox(height: 16),
      Text(
        'Não foi possível iniciar o FinaMind.',
        style: Theme.of(context).textTheme.titleMedium,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      const Text(
        'Seus dados continuam neste dispositivo. Verifique o navegador e tente novamente.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Tentar novamente'),
      ),
    ],
  );
}
