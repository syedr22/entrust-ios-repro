// Minimal app to reproduce Entrust IDV SDK (entrust_idvsdk_flutter) behaviour on
// iOS vs Android. No backend: paste an SDK token, pick a market and a document.
//
// Each market opens its document list the way the YouTrip app does on iOS:
//  - SG: pushed inside the main Flutter screen (no full-screen modal).
//  - MY, AU: a second Flutter screen that native iOS presents full-screen
//    (modalPresentationStyle = .fullScreen) from the window's root view controller.
// "How to show the market screen" overrides that, to compare both on any market.
import 'dart:async';
import 'dart:io';

import 'package:entrust_idvsdk_flutter/entrust_idvsdk_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _native = MethodChannel('idv_repro/native');

void main() => runApp(const ReproApp());

class ReproApp extends StatelessWidget {
  const ReproApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Entrust iOS repro',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      onGenerateRoute: (settings) {
        final uri = Uri.parse(settings.name ?? '/');
        final token = uri.queryParameters['token'] ?? '';
        Widget page;
        switch (uri.path) {
          case '/market':
            page = MarketPage(
              market: markets.firstWhere(
                (m) => m.code == uri.queryParameters['m'],
              ),
              token: token,
              inFullScreenModal: true,
            );
          case '/studio':
            page = StudioPage(token: token, inFullScreenModal: true);
          default:
            page = const HomePage();
        }
        return MaterialPageRoute(builder: (_) => page);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Markets and their documents (same presets as the YouTrip app)
// ---------------------------------------------------------------------------

class DocOption {
  const DocOption(this.label, {this.type, this.generic, this.note});
  final String label;
  final DocumentType? type;
  final GenericDocument? generic;
  final String? note;
}

class Market {
  const Market(
    this.code,
    this.name,
    this.country,
    this.fullScreenInApp,
    this.docs,
  );
  final String code;
  final String name;
  final String country; // ISO 3166-1 alpha-3, as preset by the app
  final bool
  fullScreenInApp; // how the YouTrip app shows this market's flow on iOS
  final List<DocOption> docs;
}

const _sgPass = GenericDocument(
  id: 'sg_pass',
  country: 'SGP',
  pages: 2,
  title: 'Singapore Pass',
  subtitle: 'Employment Pass, S Pass, Work Permit and other passes',
);

const markets = [
  Market('SG', 'Singapore', 'SGP', false, [
    DocOption(
      'NRIC (Singaporean / PR)',
      type: DocumentType.nationalIdentityCard,
    ),
    DocOption(
      'Pass holders (EP, S Pass, Work Permit…)',
      generic: _sgPass,
      note: 'Generic document "Singapore Pass"',
    ),
  ]),
  Market('MY', 'Malaysia', 'MYS', true, [
    DocOption('MyKad / MyTentera', type: DocumentType.nationalIdentityCard),
    DocOption('MyPR', type: DocumentType.residencePermit),
    DocOption('Foreign passport', type: DocumentType.passport),
  ]),
  Market('AU', 'Australia', 'AUS', true, [
    DocOption(
      'Australian driver\'s licence',
      type: DocumentType.drivingLicence,
    ),
    DocOption('Passport', type: DocumentType.passport),
  ]),
];

DocumentFiltering filteringFor(DocOption doc, String country) {
  if (doc.generic != null) {
    final g = doc.generic!;
    return DocumentFiltering(
      include: [
        DocumentSelection(
          id: g.id,
          documentType: DocumentType.genericDocument,
          issuingCountry: g.country,
        ),
      ],
      extend: [g],
    );
  }
  return DocumentFiltering(
    include: [
      DocumentSelection(documentType: doc.type!, issuingCountry: country),
    ],
  );
}

// ---------------------------------------------------------------------------
// Home
// ---------------------------------------------------------------------------

enum Presentation { likeApp, mainScreen, fullScreen }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _token = TextEditingController();
  Presentation _presentation = Presentation.likeApp;

  bool _fullScreenFor(bool appDefault) => switch (_presentation) {
    Presentation.likeApp => appDefault,
    Presentation.mainScreen => false,
    Presentation.fullScreen => true,
  };

  /// Shows [inline] in this Flutter screen, or asks native iOS to present
  /// [route] (with the token) as a full-screen modal on a second Flutter screen.
  Future<void> _open({
    required String route,
    Map<String, String> params = const {},
    required bool fullScreen,
    required Widget inline,
  }) async {
    if (fullScreen && Platform.isIOS) {
      final r = Uri(
        path: route,
        queryParameters: {...params, 'token': _token.text.trim()},
      ).toString();
      await _native.invokeMethod('openFullScreen', {'route': r});
    } else {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => inline));
    }
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Entrust iOS repro')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _token,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'SDK token',
              hintText: 'Paste a fresh SDK token (Classic or Studio)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'How to show the market screen (iOS)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          RadioGroup<Presentation>(
            groupValue: _presentation,
            onChanged: (v) => setState(() => _presentation = v!),
            child: const Column(
              children: [
                RadioListTile(
                  value: Presentation.likeApp,
                  title: Text('Like the YouTrip app'),
                  subtitle: Text(
                    'SG in the main screen · MY, AU full-screen modal',
                  ),
                ),
                RadioListTile(
                  value: Presentation.mainScreen,
                  title: Text('Always in the main screen'),
                ),
                RadioListTile(
                  value: Presentation.fullScreen,
                  title: Text('Always as a full-screen modal'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Onboarding (Classic)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final m in markets) ...[
                Expanded(
                  child: FilledButton(
                    onPressed: () => _open(
                      route: '/market',
                      params: {'m': m.code},
                      fullScreen: _fullScreenFor(m.fullScreenInApp),
                      inline: MarketPage(
                        market: m,
                        token: _token.text.trim(),
                        inFullScreenModal: false,
                      ),
                    ),
                    child: Text(m.code),
                  ),
                ),
                if (m != markets.last) const SizedBox(width: 12),
              ],
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Login face check (Studio)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.face),
            label: const Text('New device / re-enrolment face check'),
            onPressed: () {
              _open(
                route: '/studio',
                // The app shows its MY/AU login flows full-screen; use the radio above to compare.
                fullScreen: _fullScreenFor(true),
                inline: StudioPage(
                  token: _token.text.trim(),
                  inFullScreenModal: false,
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            'Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SDK runner shared by the market and Studio pages
// ---------------------------------------------------------------------------

mixin SdkRunner<T extends StatefulWidget> on State<T> {
  final log = <String>[];
  EntrustIdv? _idv;
  DateTime? _startedAt;
  Timer? _ticker;

  bool get running => _idv != null;
  int get waitingSecs =>
      running ? DateTime.now().difference(_startedAt!).inSeconds : 0;

  void addLog(String line) {
    final t = DateTime.now().toIso8601String().substring(11, 23);
    debugPrint('[IDV-REPRO] $line');
    setState(() => log.insert(0, '$t  $line'));
  }

  void startSdk(SdkParameters params, String description) {
    late final EntrustIdv idv;
    idv = EntrustIdv(
      callbacks: Callbacks(
        onComplete: (results) {
          final parts = <String>[];
          for (final entry in results.entries) {
            final r = entry.value;
            if (r is DocumentCaptureResult) {
              for (final side in r.sides) {
                parts.add('${side.side.name}=${side.id}');
              }
            } else if (r is FaceMotionCaptureResult) {
              parts.add('faceMotion=${r.id}');
            } else {
              parts.add('${entry.key}=${r.runtimeType}');
            }
          }
          _finish(
            idv,
            'onComplete: ${parts.isEmpty ? '(empty)' : parts.join(', ')}',
          );
        },
        onUserExit: (action) => _finish(idv, 'onUserExit: ${action.name}'),
        onError: (e) => _finish(
          idv,
          'onError: type=${e.type.value} category=${e.category.value} message=${e.message}',
        ),
      ),
    );
    setState(() {
      _idv = idv;
      _startedAt = DateTime.now();
    });
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    addLog('start $description');
    idv.start(params);
  }

  void _finish(EntrustIdv idv, String line) {
    if (!identical(idv, _idv)) return;
    _ticker?.cancel();
    addLog('$line  (after ${waitingSecs}s)');
    idv.dispose();
    setState(() => _idv = null);
  }

  void giveUp() {
    _ticker?.cancel();
    addLog(
      'No callback received; abandoned by the tester after ${waitingSecs}s',
    );
    _idv?.dispose();
    setState(() => _idv = null);
  }

  void disposeRunner() {
    _ticker?.cancel();
    _idv?.dispose();
  }

  List<Widget> runnerWidgets(BuildContext context) => [
    if (running) ...[
      const SizedBox(height: 16),
      Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Waiting for the SDK… ${waitingSecs}s, no callback yet',
            ),
          ),
          TextButton(onPressed: giveUp, child: const Text('Give up')),
        ],
      ),
    ],
    const Divider(height: 32),
    Row(
      children: [
        const Expanded(
          child: Text('Log', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        TextButton(
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: log.reversed.join('\n'))),
          child: const Text('Copy'),
        ),
        TextButton(
          onPressed: () => setState(log.clear),
          child: const Text('Clear'),
        ),
      ],
    ),
    for (final l in log)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: SelectableText(
          l,
          style: const TextStyle(fontFamily: 'Menlo', fontSize: 12),
        ),
      ),
  ];

  Widget closeButton(bool inFullScreenModal) => IconButton(
    icon: const Icon(Icons.close),
    tooltip: 'Close',
    onPressed: running
        ? null
        : () => inFullScreenModal
              ? _native.invokeMethod('closeFullScreen')
              : Navigator.of(context).pop(),
  );

  String presentationLabel(bool inFullScreenModal) =>
      inFullScreenModal ? 'full-screen modal' : 'main screen';
}

// ---------------------------------------------------------------------------
// Market page: the document options of one market (Classic)
// ---------------------------------------------------------------------------

class MarketPage extends StatefulWidget {
  const MarketPage({
    super.key,
    required this.market,
    required this.token,
    required this.inFullScreenModal,
  });
  final Market market;
  final String token;
  final bool inFullScreenModal;

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> with SdkRunner {
  bool _withFace = true;

  void _launch(DocOption doc) {
    if (widget.token.isEmpty) {
      addLog('No SDK token: go back and paste one first');
      return;
    }
    final m = widget.market;
    startSdk(
      ClassicParameters(
        sdkToken: widget.token,
        steps: [
          Document(
            documentFiltering: filteringFor(doc, m.country),
            nfcPolicy: NfcPolicy.disabled,
          ),
          if (_withFace) FaceMotion(recordAudio: false),
        ],
      ),
      'Classic · ${m.code} · ${doc.label} · preset ${doc.generic != null ? 'generic ${doc.generic!.id}' : '${doc.type!.name} ${m.country}'}'
      ' · face: $_withFace · ${Platform.operatingSystem} · ${presentationLabel(widget.inFullScreenModal)}',
    );
  }

  @override
  void dispose() {
    disposeRunner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.market;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('${m.name} · choose your ID'),
        backgroundColor: widget.inFullScreenModal
            ? Colors.amber.shade200
            : null,
        actions: [closeButton(widget.inFullScreenModal)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Shown as: ${presentationLabel(widget.inFullScreenModal)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final doc in m.docs)
            Card(
              child: ListTile(
                title: Text(doc.label),
                subtitle: Text(
                  doc.note ?? 'Preset: ${doc.type!.name} · ${m.country}',
                ),
                trailing: const Icon(Icons.chevron_right),
                enabled: !running,
                onTap: () => _launch(doc),
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include face motion step'),
            value: _withFace,
            onChanged: running ? null : (v) => setState(() => _withFace = v),
          ),
          ...runnerWidgets(context),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Studio page: login face check (new device / re-enrolment)
// ---------------------------------------------------------------------------

class StudioPage extends StatefulWidget {
  const StudioPage({
    super.key,
    required this.token,
    required this.inFullScreenModal,
  });
  final String token;
  final bool inFullScreenModal;

  @override
  State<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends State<StudioPage> with SdkRunner {
  @override
  void dispose() {
    disposeRunner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Verify it\'s you'),
        backgroundColor: widget.inFullScreenModal
            ? Colors.amber.shade200
            : null,
        actions: [closeButton(widget.inFullScreenModal)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Shown as: ${presentationLabel(widget.inFullScreenModal)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          const Text(
            'Logging in on a new device needs a quick face check. '
            'This starts the Entrust Studio workflow behind the pasted token.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.face),
            label: const Text('Start face check (Studio)'),
            onPressed: running
                ? null
                : () {
                    if (widget.token.isEmpty) {
                      addLog(
                        'No SDK token: go back and paste a Studio token first',
                      );
                      return;
                    }
                    startSdk(
                      StudioParameters(sdkToken: widget.token),
                      'Studio · ${Platform.operatingSystem} · ${presentationLabel(widget.inFullScreenModal)}',
                    );
                  },
          ),
          ...runnerWidgets(context),
        ],
      ),
    );
  }
}
