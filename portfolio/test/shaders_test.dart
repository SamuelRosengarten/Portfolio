import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// The painter falls back to the plain path if a shader fails to load, so a
/// broken one would ship unnoticed. This makes it loud.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the sprite shader compiles and takes its uniforms', () async {
    final p = await ui.FragmentProgram.fromAsset('shaders/sprite.frag');
    final sh = p.fragmentShader();
    expect(() => sh.setFloat(0, 1), returnsNormally);
    sh.dispose();
  });

  test('the portal shader compiles and takes its uniforms', () async {
    final p = await ui.FragmentProgram.fromAsset('shaders/portal.frag');
    final sh = p.fragmentShader();
    expect(() => sh.setFloat(7, 1), returnsNormally);
    sh.dispose();
  });

  test('the world shader compiles and exposes its light arrays', () async {
    final p = await ui.FragmentProgram.fromAsset('shaders/world.frag');
    final sh = p.fragmentShader();
    expect(sh.getUniformVec4Array('uDyn').length, 12);
    expect(sh.getUniformVec4Array('uRing').length, 3);
    sh.dispose();
  });

  test('the scene shader compiles and exposes its light arrays', () async {
    final p = await ui.FragmentProgram.fromAsset('shaders/scene.frag');
    final sh = p.fragmentShader();
    expect(sh.getUniformVec4Array('uLight').length, 32);
    expect(sh.getUniformVec4Array('uTint').length, 32);
    sh.dispose();
  });
}
