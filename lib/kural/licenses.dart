import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Credits shown on the Licenses page, beside the packages Flutter adds itself.
void registerContentLicenses() {
  LicenseRegistry.addLicense(() async* {
    const files = {
      'Thirukkural dataset': 'assets/data/THIRUKKURAL_LICENSE.txt',
      'Project Madurai e-texts': 'assets/data/PROJECT_MADURAI_NOTICE.txt',
      'Noto Sans Tamil': 'assets/fonts/notosanstamil-OFL.txt',
      'Baloo Thambi 2': 'assets/fonts/baloothambi2-OFL.txt',
      'Kavivanar': 'assets/fonts/kavivanar-OFL.txt',
      'Plus Jakarta Sans': 'assets/fonts/OFL.txt',
    };
    for (final entry in files.entries) {
      yield LicenseEntryWithLineBreaks([
        entry.key,
      ], await rootBundle.loadString(entry.value));
    }
    yield const LicenseEntryWithLineBreaks(
      ['Sagius philosopher quotes'],
      'English selection: Sagius, https://sagius.app/datasets/'
      'philosopher-quotes, licensed under CC BY 4.0. '
      'Tamil renderings by Nex30.',
    );
  });
}
