import 'package:cantae/infrastructure/files/method_channel_free_space_reader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (STU-38): the reader calls the wrong channel or method, or
// loses the value; a platform without the handler, a platform error or an
// unexpected value crashes the extraction instead of returning null
// (unknown, so the extraction is not blocked).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cantae/storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('returns the free bytes the platform reports', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return 5368709120;
    });

    expect(await const MethodChannelFreeSpaceReader().freeBytes(), 5368709120);
    expect(calls, ['freeBytes']);
  });

  test('returns null when the platform has no handler', () async {
    expect(await const MethodChannelFreeSpaceReader().freeBytes(), isNull);
  });

  test('returns null when the platform reports an error', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'unavailable');
    });

    expect(await const MethodChannelFreeSpaceReader().freeBytes(), isNull);
  });

  test('returns null when the platform answers something other than an int',
      () async {
    messenger.setMockMethodCallHandler(channel, (call) async => '5 GB');

    expect(await const MethodChannelFreeSpaceReader().freeBytes(), isNull);
  });
}
