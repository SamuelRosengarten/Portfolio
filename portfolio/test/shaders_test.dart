import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/pixel/pixel_stage.dart';

/// The stage falls back to showing itself unlit if a shader fails to load, so
/// a broken one would ship unnoticed. This makes it loud.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the pixel stage has everything it needs to light a scene', () async {
    await StageShaders.instance.load();
    expect(StageShaders.instance.ready, isTrue);
  });
}
