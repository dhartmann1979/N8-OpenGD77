
import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';


void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    // N8: nur Desktop. Android/iOS haben kein hidapi; dort laeuft USB ueber die App selbst.
    final os = input.config.code.targetOS;
    if (os != OS.windows && os != OS.macOS && os != OS.linux) return;

    // N8: hidapi-Quellcode liegt im Paket (csrc/, hidapi 0.15.0), kein Download beim Bauen.
    final sourcePath = input.packageRoot.resolve('csrc').toFilePath().replaceAll(RegExp(r'[/\\\\]$'), '');

    final targetOS = input.config.code.targetOS;

    final builder = CBuilder.library(
      name: 'hidapi',
      assetName: 'src/hidapi_bindings.g.dart',
      sources: [
        if (targetOS == OS.windows) '$sourcePath/windows/hid.c',
        if (targetOS == OS.macOS) '$sourcePath/mac/hid.c',
        if (targetOS == OS.linux) '$sourcePath/linux/hid.c',
      ],
      includes: ['$sourcePath/hidapi'],
      // native_toolchain_c only passes -framework flags when
      // language is set to objectiveC — plain C silently drops them.
      language: targetOS == OS.macOS ? Language.objectiveC : Language.c,
      frameworks: [
        if (targetOS == OS.macOS) 'IOKit',
        if (targetOS == OS.macOS) 'CoreFoundation',
        if (targetOS == OS.macOS) 'AppKit',
      ],
      libraries: [if (targetOS == OS.linux) 'udev'],
      defines: {},
    );

    await builder.run(input: input, output: output);
  });
}
