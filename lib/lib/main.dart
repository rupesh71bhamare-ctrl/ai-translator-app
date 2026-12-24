import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'mediation_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MediationManager.instance.initialize(remoteConfigUrl: '');
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: TranslatorProScreen(),
  ));
}

class TranslatorProScreen extends StatefulWidget {
  const TranslatorProScreen({super.key});

  @override
  State<TranslatorProScreen> createState() => _TranslatorProScreenState();
}

class _TranslatorProScreenState extends State<TranslatorProScreen> {
  final TextEditingController _inputController = TextEditingController();
  final FlutterTts _flutterTts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  TranslateLanguage _sourceLang = TranslateLanguage.marathi;
  TranslateLanguage _targetLang = TranslateLanguage.english;

  String _translatedText = '';
  bool _isTranslating = false;
  bool _isListening = false;
  int _translationCount = 0;
  bool _isVoiceUnlocked = false;
  Widget _bannerWidget = const SizedBox.shrink();

  final Map<String, TranslateLanguage> _languages = {
    'Marathi (मराठी)': TranslateLanguage.marathi,
    'English (अंग्रेज़ी)': TranslateLanguage.english,
    'Hindi (हिंदी)': TranslateLanguage.hindi,
    'Spanish (स्पेनिश)': TranslateLanguage.spanish,
    'French (फ्रेंच)': TranslateLanguage.french,
    'German (जर्मन)': TranslateLanguage.german,
  };

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  Future<void> _loadBanner() async {
    final banner = await MediationManager.instance.getBannerWidget();
    if (mounted) setState(() => _bannerWidget = banner);
  }

  void _swapLanguages() {
    setState(() {
      final temp = _sourceLang;
      _sourceLang = _targetLang;
      _targetLang = temp;
      _inputController.text = _translatedText;
      _translatedText = '';
    });
  }

  Future<void> _toggleListening() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: _sourceLang == TranslateLanguage.marathi
              ? 'mr_IN'
              : (_sourceLang == TranslateLanguage.hindi ? 'hi_IN' : 'en_US'),
          onResult: (val) => setState(() => _inputController.text = val.recognizedWords),
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  Future<void> _translateText() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isTranslating = true);

    try {
      final translator = OnDeviceTranslator(
        sourceLanguage: _sourceLang,
        targetLanguage: _targetLang,
      );
      final result = await translator.translateText(text);
      await translator.close();

      setState(() {
        _translatedText = result;
        _isTranslating = false;
        _translationCount++;
      });

      if (_translationCount % 3 == 0) {
        MediationManager.instance.showInterstitial();
      }
    } catch (e) {
      setState(() {
        _translatedText = 'पहली बार भाषा डाउनलोड हो रही है, इंटरनेट चालू रखें...';
        _isTranslating = false;
      });
    }
  }

  Future<void> _speakTranslation() async {
    if (_translatedText.isEmpty) return;

    if (!_isVoiceUnlocked) {
      MediationManager.instance.showRewarded(
        onUserEarnedReward: () {
          setState(() => _isVoiceUnlocked = true);
          _playTts();
        },
      );
    } else {
      _playTts();
    }
  }

  Future<void> _playTts() async {
    await _flutterTts.setLanguage(_targetLang.bcpCode);
    await _flutterTts.speak(_translatedText);
  }

  @override
  void dispose() {
    _inputController.dispose();
    _flutterTts.stop();
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Voice & Text Translator Pro'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<TranslateLanguage>(
                    initialValue: _sourceLang,
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
                    items: _languages.entries
                        .map((e) => DropdownMenuItem(value: e.value, child: Text(e.key, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (val) => setState(() => _sourceLang = val!),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.swap_horiz, size: 30, color: Colors.indigo),
                  onPressed: _swapLanguages,
                ),
                Expanded(
                  child: DropdownButtonFormField<TranslateLanguage>(
                    initialValue: _targetLang,
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
                    items: _languages.entries
                        .map((e) => DropdownMenuItem(value: e.value, child: Text(e.key, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (val) => setState(() => _targetLang = val!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _inputController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'बोलें या यहाँ लिखें (Marathi / English)...',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.indigo, size: 28),
                  onPressed: _toggleListening,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _isTranslating ? null : _translateText,
              icon: const Icon(Icons.translate),
              label: Text(_isTranslating ? 'अनुवाद हो रहा है...' : 'Translate (अनुवाद करें)'),
            ),
            const SizedBox(height: 20),
            if (_translatedText.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.indigo.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_translatedText, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: _speakTranslation,
                          icon: Icon(_isVoiceUnlocked ? Icons.volume_up : Icons.lock_open, color: Colors.indigo),
                          label: Text(_isVoiceUnlocked ? 'Listen (सुनें)' : 'Unlock Voice (Watch Ad)'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, color: Colors.indigo),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _translatedText));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('कॉपी किया गया!')));
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(child: _bannerWidget),
    );
  }
}
