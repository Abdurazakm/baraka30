import 'package:baraka30/services/content_store.dart';
import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/resource_manifest.dart';
import 'quick_dhikr.dart' show dhikrLabel;

// OpenDua catalogue v0.0.5, audio v0.0.3. These pins verify file identity,
// not a review of religious content. See audit/adhkar_audio.json.
const dhikrTracks = {
  'salawat': (
    '098',
    '27a6d4d94fa54c369980e6599c4f1fffdafa1044acdccc9e2989d27d46bc4e7d',
  ),
  'repent': (
    '096',
    'e33a17bb7dec1821f76705d9d8a125e60f303fb8d10f69b80550ec3612a2f048',
  ),
  'glory': (
    '240',
    '9447189125a07d06a65e1549aa508deb24e456843c0364daa6605ff477ac6114',
  ),
  'praise': (
    '188-1',
    '7a3ec1d90cbcc849356963d87254a449d60cc96b42fcc46f1308d9684cbc9866',
  ),
  'tahlil': (
    '245',
    'b2ba829e248d42583c84be17e7dc9fe7caf6de33db89227612f82beb41417803',
  ),
  'greater': (
    '241',
    '52da9f6ef5853117f05681595f37ac5741d784386fd98ba64252010dd2ccdcbb',
  ),
  'thanks': (
    '254',
    '3a9ec6c9dd0cf80a0626cf3ad80dbc890efcf424ccba28dc0d8e257929572936',
  ),
  'hawqalah': (
    '260',
    '1801096c2775136d95c35c4e661dfea8e1528fe372b615cfafa967879571854c',
  ),
  'pair': (
    '256',
    '4c36d2db12f54bbdacb3d20714164dc5c786c33946e69d26a07654e5b4f9d095',
  ),
};

Future<Uint8List> dhikrAudio(String id) async {
  final (file, pin) = dhikrTracks[id]!;
  final bytes = Uint8List.sublistView(
    await ContentStore.load('assets/audio/adhkar/OD-$file.mp3'),
  );
  if (withdrawnDigests.contains(pin) ||
      sha256.convert(bytes).toString() != pin) {
    throw const FormatException('Recording mismatch');
  }
  return bytes;
}

class DhikrAudio extends StatefulWidget {
  const DhikrAudio(this.id, {super.key});
  final String id;
  @override
  State<DhikrAudio> createState() => _DhikrAudioState();
}

class _DhikrAudioState extends State<DhikrAudio> with WidgetsBindingObserver {
  AudioPlayer? player;
  bool playing = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void stop() {
    generation++;
    if (playing) setState(() => playing = false);
    unawaited(player?.stop());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stop();
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    player?.dispose();
    super.dispose();
  }

  Future<void> play() async {
    if (playing) return stop();
    final token = ++generation;
    setState(() => playing = true);
    try {
      final bytes = await dhikrAudio(widget.id);
      if (!mounted || token != generation) return;
      player ??= AudioPlayer()
        ..onPlayerComplete.listen((_) {
          if (mounted) setState(() => playing = false);
        });
      await player!.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
    } catch (_) {
      if (!mounted || token != generation) return;
      setState(() => playing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            interfaceText(context, "This recording is unavailable."),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextButton.icon(
        onPressed: play,
        icon: Icon(
          playing ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
        ),
        label: Text(
          playing
              ? dhikrLabel(context, 'Stop', 'አቁም', 'إيقاف')
              : dhikrLabel(context, 'Listen', 'አዳምጥ', 'استمع'),
        ),
      ),
      Text(
        interfaceText(context, "Muhammad Jumah · OpenDua · CC BY 4.0"),
        style: Theme.of(context).textTheme.bodySmall,
        textAlign: TextAlign.center,
      ),
    ],
  );
}
