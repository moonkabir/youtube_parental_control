import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';

void main() {
  test('formats durations cleanly', () {
    expect(TimeFormatter.formatDuration(4 * 3600 + 30 * 60), '4h 30m');
    expect(TimeFormatter.formatDuration(6 * 3600), '6h');
    expect(TimeFormatter.formatDuration(5400), '1h 30m');
    expect(TimeFormatter.formatDuration(45), '45s');
  });

  test('formats minutes cleanly', () {
    expect(TimeFormatter.formatMinutes(360), '6h');
    expect(TimeFormatter.formatMinutes(15), '15m');
    expect(TimeFormatter.formatMinutes(135), '2h 15m');
  });
}
