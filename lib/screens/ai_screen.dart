import 'package:flutter/material.dart';
import '../services/ai_chat_service.dart';
import '../services/meal_store.dart';
import '../services/voice_service.dart';
import '../widgets/ai_widgets.dart';
import '../widgets/glass_widgets.dart';

class _Msg {
  const _Msg(this.fromUser, this.text);
  final bool fromUser;
  final String text;
}

class AiScreen extends StatefulWidget {
  const AiScreen({super.key});

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final List<_Msg> _msgs = [];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _thinking = false;
  bool _streaming = false; // answer still arriving
  bool _listening = false; // microphone is on
  bool _byVoice = false; // the last question was spoken
  String? _error;
  final _voice = VoiceService.instance;

  static const _suggestions = [
    'Build me a high-protein dinner plan',
    'Is my last meal healthy?',
    'Low-calorie snack ideas',
    'How much water should I drink?',
  ];

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    _voice.onSpeakingChanged = () {
      if (mounted) setState(() {});
    };
    _voice.loadSettings().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _voice.onSpeakingChanged = null;
    _voice.stop();
    _voice.stopListening();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown({bool smooth = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (smooth) {
        _scroll.animateTo(end,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  Future<void> _send([String? preset, bool fromVoice = false]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _thinking) return;
    _byVoice = fromVoice;
    _voice.stop();
    _input.clear();
    setState(() => _msgs.add(_Msg(true, text)));
    await _ask();
  }

  Future<void> _ask() async {
    final turns = _msgs.map((m) => ChatTurn(m.fromUser, m.text)).toList();
    setState(() {
      _thinking = true;
      _error = null;
    });
    _scrollDown();

    var started = false;
    final buffer = StringBuffer();
    _streaming = true;
    try {
      await for (final chunk in AiChatService.askStream(turns, MealStore.instance)) {
        if (!mounted) return;
        buffer.write(chunk);
        setState(() {
          if (!started) {
            started = true;
            _thinking = false; // first words arrived: swap the orb for the answer
            _msgs.add(_Msg(false, buffer.toString()));
          } else {
            _msgs[_msgs.length - 1] = _Msg(false, buffer.toString());
          }
        });
        _scrollDown(smooth: false);
      }
      if (!started && mounted) {
        setState(() => _error = 'The AI did not return an answer. Please try again.');
      }
    } catch (e) {
      // Keep any text that already arrived; only show an error if nothing did.
      if (!started && mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() {
          _thinking = false;
          _streaming = false;
        });
      }
      _scrollDown();
      // Spoken question: answer out loud too.
      if (started && _byVoice && _voice.autoSpeak && mounted) {
        _voice.speak(buffer.toString());
      }
    }
  }

  // ======================= VOICE =======================

  Future<void> _toggleMic() async {
    if (_listening) {
      await _voice.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (_thinking) return;
    setState(() => _listening = true);
    final err = await _voice.listen(
      onWords: (w) {
        if (!mounted) return;
        _input.text = w;
        _input.selection = TextSelection.collapsed(offset: w.length);
      },
      onDone: (w) {
        if (!mounted) return;
        setState(() => _listening = false);
        if (w.trim().isNotEmpty) _send(w, true);
      },
      onStopped: () {
        if (mounted && _listening) setState(() => _listening = false);
      },
    );
    if (err != null && mounted) {
      setState(() => _listening = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.redAccent,
        content: Text(err),
      ));
    }
  }

  void _cycleLang() {
    final i = kVoiceLangs.indexOf(_voice.lang);
    _voice.setLang(kVoiceLangs[(i + 1) % kVoiceLangs.length]);
    setState(() {});
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
      content: Text('Voice language: ${const {'en': 'English', 'ur': 'Urdu', 'hi': 'Hindi'}[_voice.lang.code]}'),
    ));
  }

  void _newChat() {
    _voice.stop();
    setState(() {
      _msgs.clear();
      _error = null;
      _thinking = false;
    });
  }

  // ======================= BUILD =======================

  @override
  Widget build(BuildContext context) {
    final welcome = _msgs.isEmpty && !_thinking;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: kBg,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Welcome background: deep green fading into the app background
          AnimatedOpacity(
            duration: const Duration(milliseconds: 700),
            opacity: welcome ? 1 : 0,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF4C9A3B), Color(0xFF2A6B2C), Color(0xFF123018), kBg],
                  stops: [0, 0.35, 0.7, 1],
                ),
              ),
            ),
          ),
          // Chat background: soft green glow at the bottom
          Positioned(
            bottom: -140,
            left: -60,
            right: -60,
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 700),
                opacity: welcome ? 0 : 1,
                child: Container(
                  height: 420,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [kGreen.withOpacity(0.28), kGreen.withOpacity(0)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(),
                Expanded(child: welcome ? _welcome() : _chat()),
                if (welcome) _suggestionCards(),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    10,
                    16,
                    MediaQuery.of(context).viewInsets.bottom > 0
                        ? MediaQuery.of(context).viewInsets.bottom + 8
                        : bottomPad + 8,
                  ),
                  child: _inputBar(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= HEADER =======================

  Widget _header() {
    final name = MealStore.instance.profile.firstName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          const GlassStarBadge(size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Fitai AI',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                Text('Hi $name, ask me about nutrition',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white60)),
              ],
            ),
          ),
          GlassCard(
            onTap: () => setState(() => _voice.setAutoSpeak(!_voice.autoSpeak)),
            radius: 22,
            blur: 12,
            padding: const EdgeInsets.all(10),
            child: Icon(
              _voice.autoSpeak ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              size: 18,
              color: _voice.autoSpeak ? kGreen : Colors.white54,
            ),
          ),
          const SizedBox(width: 8),
          if (_msgs.isNotEmpty)
            GlassCard(
              onTap: _newChat,
              radius: 22,
              blur: 12,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 16),
                  SizedBox(width: 4),
                  Text('New chat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ======================= WELCOME =======================

  Widget _welcome() {
    final name = MealStore.instance.profile.firstName;
    return LayoutBuilder(
      builder: (context, c) {
        final orb = (c.maxHeight * 0.55).clamp(150.0, 300.0).toDouble();
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AiOrb(size: orb),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    'What are we eating\ntoday, $name?',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Meals, macros, plans and healthy habits',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _suggestionCards() {
    return SizedBox(
      height: 112,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _suggestions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          return SizedBox(
            width: 150,
            child: GlassCard(
              onTap: () => _send(_suggestions[i]),
              radius: 24,
              blur: 16,
              tint: Colors.black,
              opacity: 0.18,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const GeminiStar(size: 18),
                  const Spacer(),
                  Text(
                    _suggestions[i],
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.25),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ======================= CHAT =======================

  Widget _chat() {
    final extra = (_thinking ? 1 : 0) + (_error != null ? 1 : 0);
    return ListView.builder(
      controller: _scroll,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: _msgs.length + extra,
      itemBuilder: (context, i) {
        if (i < _msgs.length) return _bubble(_msgs[i]);
        if (_thinking && i == _msgs.length) return _thinkingRow();
        return _errorRow();
      },
    );
  }

  Widget _bubble(_Msg m) {
    final maxW = MediaQuery.of(context).size.width * 0.78;
    if (m.fromUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          constraints: BoxConstraints(maxWidth: maxW),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF5DAA3A), Color(0xFF3C7F2A)]),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(22),
              topRight: Radius.circular(22),
              bottomLeft: Radius.circular(22),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Text(m.text, style: const TextStyle(fontSize: 15, height: 1.35)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 10),
            child: const GeminiStar(size: 22),
          ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: maxW),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1E1C).withOpacity(0.85),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(22),
                ),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _richReply(m.text),
                  if (!(_streaming && identical(m, _msgs.last))) ...[
                    const SizedBox(height: 8),
                    _listenButton(m.text),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _thinkingRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: const [
          SizedBox(width: 56, height: 56, child: AiOrb(size: 56, active: true)),
          SizedBox(width: 6),
          Text('Fitai is thinking...',
              style: TextStyle(fontSize: 12.5, color: Colors.white54)),
        ],
      ),
    );
  }

  Widget _errorRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.16),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_error ?? '', style: const TextStyle(fontSize: 13.5, height: 1.35)),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _thinking ? null : _ask,
              child: const Text('Try again',
                  style: TextStyle(
                      color: kGreen, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _listenButton(String text) {
    final on = _voice.speaking == text;
    return GestureDetector(
      onTap: () => on ? _voice.stop() : _voice.speak(text),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: on ? kGreen.withOpacity(0.22) : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(on ? Icons.stop_rounded : Icons.volume_up_rounded,
                size: 15, color: on ? kGreen : Colors.white70),
            const SizedBox(width: 5),
            Text(on ? 'Stop' : 'Listen',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: on ? kGreen : Colors.white70)),
          ],
        ),
      ),
    );
  }

  // Minimal markdown: **bold**, "* " bullets and "#" headings.
  Widget _richReply(String text) {
    final children = <Widget>[];
    for (final raw in text.trim().split('\n')) {
      var line = raw.trimRight();
      if (line.trim().isEmpty) {
        children.add(const SizedBox(height: 6));
        continue;
      }
      final t = line.trimLeft();
      var bullet = false;
      var heading = false;
      if (t.startsWith('* ') || t.startsWith('- ')) {
        bullet = true;
        line = t.substring(2);
      } else if (t.startsWith('#')) {
        heading = true;
        line = t.replaceFirst(RegExp(r'^#+\s*'), '');
      }
      final span = _spans(line, heading ? FontWeight.w800 : FontWeight.w400);
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: bullet
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('\u2022  ', style: TextStyle(color: kGreen, fontSize: 15)),
                  Expanded(child: Text.rich(span)),
                ],
              )
            : Text.rich(span),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  TextSpan _spans(String s, FontWeight base) {
    final parts = s.split('**');
    return TextSpan(
      style: TextStyle(color: Colors.white, fontSize: 14.5, height: 1.4, fontWeight: base),
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null,
          ),
      ],
    );
  }

  // ======================= INPUT =======================

  Widget _inputBar() {
    final canSend = _input.text.trim().isNotEmpty && !_thinking;
    return GlassCard(
      radius: 30,
      blur: 18,
      tint: Colors.black,
      opacity: 0.22,
      padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
      child: Row(
        children: [
          GestureDetector(
            onTap: _listening ? null : _cycleLang,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(_voice.lang.label,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: kGreen)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: const TextStyle(fontSize: 15),
              decoration: InputDecoration(
                hintText: _listening ? 'Listening... speak now' : 'Ask or tap the mic...',
                hintStyle: TextStyle(color: Colors.white38),
                border: InputBorder.none,
                isCollapsed: true,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (!canSend && !_thinking)
            GestureDetector(
              onTap: _toggleMic,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _listening ? Colors.redAccent : Colors.white.withOpacity(0.12),
                  boxShadow: _listening
                      ? [BoxShadow(color: Colors.redAccent.withOpacity(0.55), blurRadius: 18)]
                      : null,
                ),
                child: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 22, color: Colors.white),
              ),
            )
          else
          GestureDetector(
            onTap: canSend ? _send : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: canSend
                    ? const LinearGradient(colors: [Color(0xFF9BE06F), Color(0xFF4FA24A)])
                    : null,
                color: canSend ? null : Colors.white.withOpacity(0.10),
                boxShadow: canSend
                    ? [BoxShadow(color: kGreen.withOpacity(0.45), blurRadius: 16)]
                    : null,
              ),
              child: Icon(
                Icons.arrow_upward_rounded,
                size: 22,
                color: canSend ? Colors.black : Colors.white38,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
