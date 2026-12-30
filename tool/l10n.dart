import 'dart:convert';
import 'dart:io';

/// Collects every tr() and trn() text of lib/ into assets/l10n/en.json, the
/// file to copy and translate. With another language present, it lists what is
/// missing or no longer used there.   dart run tool/l10n.dart
void main() {
  const quoted = r"""((?:'(?:[^'\\\n]|\\.)*'\s*|"(?:[^"\\\n]|\\.)*"\s*)+)""";
  final one = RegExp(r'\btr\(\s*' + quoted + r'[,)]');
  final two = RegExp(
    r'\btrn\(\s*(?:[^,()]|\((?:[^()]|\([^()]*\))*\))+,\s*' +
        quoted +
        r',\s*' +
        quoted +
        r'[,)]',
  );
  final any = RegExp(r'\btrn?\(');
  final keys = <String>{};
  var calls = 0, found = 0;
  for (final f in Directory(
    'lib',
  ).listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart') || f.path.endsWith('core/l10n.dart')) {
      continue;
    }
    final code = f.readAsStringSync().replaceAll(
      RegExp(r'^\s*//.*$', multiLine: true),
      '',
    );
    calls += any.allMatches(code).length;
    for (final m in one.allMatches(code)) {
      found++;
      keys.add(_text(m[1]!));
    }
    for (final m in two.allMatches(code)) {
      found++;
      keys.addAll([_text(m[1]!), _text(m[2]!)]);
    }
  }
  if (calls != found) {
    stderr.writeln('$calls calls but only $found readable: use plain texts.');
    exitCode = 1;
  }
  final sorted = keys.toList()..sort();
  File('assets/l10n/en.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({for (final k in sorted) k: k})}\n',
  );
  stdout.writeln('${keys.length} texts');
  for (final f in Directory('assets/l10n').listSync().whereType<File>()) {
    if (!f.path.endsWith('.json') || f.path.endsWith('en.json')) continue;
    final have = (jsonDecode(f.readAsStringSync()) as Map).keys.toSet();
    final missing = keys.difference(have.cast());
    stdout.writeln('${f.path}: ${missing.length} missing');
    missing.forEach(stdout.writeln);
  }
}

String _text(String literals) => [
  for (final m in RegExp(
    r"""'((?:[^'\\]|\\.)*)'|["]((?:[^"\\]|\\.)*)["]""",
  ).allMatches(literals))
    (m[1] ?? m[2]!).replaceAllMapped(
      RegExp(r'\\(.)'),
      (e) => e[1] == 'n' ? '\n' : e[1]!,
    ),
].join();
