import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';

class SupabaseService {
  static Future<void> init() => Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );
}
