#!/bin/bash

# ============================================================
#   Flutter Project Generator — Clean Architecture
#   Packages: Bloc, Dio, Go Router, Equatable,
#             GetIt, Shared Preferences, Flutter Secure Storage
#   Usage: ./create_flutter_app.sh <project_name> [org_name]
#   Example: ./create_flutter_app.sh my_app com.mycompany
# ============================================================

# ---------- Colors ----------
echo "Script started"
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# ---------- Helpers ----------
STEP=0
TOTAL_STEPS=5
step()    { STEP=$((STEP+1)); echo -e "\n${BLUE}${BOLD}[$STEP/$TOTAL_STEPS]${NC} ${CYAN}$1${NC}"; }
success() { echo -e "  ${GREEN}✅ $1${NC}"; }
error()   { echo -e "  ${RED}❌ $1${NC}"; exit 1; }
info()    { echo -e "  ${YELLOW}→ $1${NC}"; }

# ---------- Validate ----------
if [ -z "$1" ]; then
  echo -e "${RED}Usage: ./create_flutter_app.sh <project_name> [org_name]${NC}"
  echo -e "${YELLOW}Example: ./create_flutter_app.sh my_app com.mycompany${NC}"
  exit 1
fi

PROJECT_NAME=$1
ORG_NAME=${2:-"com.example"}
PACKAGE_NAME="${ORG_NAME}.${PROJECT_NAME}"

# ---------- Banner ----------
echo -e "\n${CYAN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}${BOLD}║     🚀 Flutter Clean Architecture Generator      ║${NC}"
echo -e "${CYAN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo -e "  ${BOLD}Project :${NC} ${GREEN}$PROJECT_NAME${NC}"
echo -e "  ${BOLD}Package :${NC} ${GREEN}$PACKAGE_NAME${NC}"
echo -e "  ${BOLD}Org     :${NC} ${GREEN}$ORG_NAME${NC}"

# ============================================================
# STEP 1 — Create Flutter Project
# ============================================================
step "Creating Flutter project..."

flutter create \
  --org "$ORG_NAME" \
  --project-name "$PROJECT_NAME" \
  "$PROJECT_NAME" > /dev/null \
  || error "Failed to create Flutter project. Is Flutter installed?"

cd "$PROJECT_NAME" || error "Could not enter project directory"

success "Flutter project created"

# ============================================================
# STEP 2 — Add Packages
# ============================================================
step "Adding packages..."

info "Adding dependencies..."
flutter pub add \
  flutter_bloc \
  bloc \
  dio \
  go_router \
  equatable \
  get_it \
  shared_preferences \
  flutter_secure_storage \
  > /dev/null || error "Failed to add dependencies"

info "Adding dev dependencies..."
flutter pub add --dev \
  bloc_test \
  mocktail \
  > /dev/null || error "Failed to add dev dependencies"

success "All packages added"
echo ""
echo -e "  ${BOLD}Dependencies:${NC}"
echo -e "  • flutter_bloc           — State management"
echo -e "  • dio                    — HTTP client"
echo -e "  • go_router              — Navigation"
echo -e "  • equatable              — Value equality"
echo -e "  • get_it                 — Dependency injection"
echo -e "  • shared_preferences     — Key-value storage"
echo -e "  • flutter_secure_storage — Encrypted storage"
echo ""
echo -e "  ${BOLD}Dev Dependencies:${NC}"
echo -e "  • bloc_test              — Bloc unit testing"
echo -e "  • mocktail               — Mocking"

# ============================================================
# STEP 3 — Create Folder Structure
# ============================================================
step "Creating Clean Architecture folder structure..."

# Core
mkdir -p lib/core/network
mkdir -p lib/core/router
mkdir -p lib/core/di
mkdir -p lib/core/error
mkdir -p lib/core/utils
mkdir -p lib/core/constants
mkdir -p lib/core/theme
mkdir -p lib/core/storage

# Example feature scaffold
mkdir -p lib/features/auth/data/datasources
mkdir -p lib/features/auth/data/models
mkdir -p lib/features/auth/data/repositories
mkdir -p lib/features/auth/domain/entities
mkdir -p lib/features/auth/domain/repositories
mkdir -p lib/features/auth/domain/usecases
mkdir -p lib/features/auth/presentation/bloc
mkdir -p lib/features/auth/presentation/pages
mkdir -p lib/features/auth/presentation/widgets

# Test folders
mkdir -p test/core
mkdir -p test/features/auth/data
mkdir -p test/features/auth/domain
mkdir -p test/features/auth/presentation

success "Folder structure created"

# ============================================================
# STEP 4 — Setup Core Files
# ============================================================
step "Setting up core files..."

# ---------- Failures ----------
cat > lib/core/error/failures.dart << 'EOF'
import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure({required this.message});

  @override
  List<Object> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure({required super.message});
}

class CacheFailure extends Failure {
  const CacheFailure({required super.message});
}

class NetworkFailure extends Failure {
  const NetworkFailure({required super.message});
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({required super.message});
}
EOF
info "core/error/failures.dart"

# ---------- Exceptions ----------
cat > lib/core/error/exceptions.dart << 'EOF'
class ServerException implements Exception {
  final String message;
  final int? statusCode;
  const ServerException({required this.message, this.statusCode});
}

class CacheException implements Exception {
  final String message;
  const CacheException({required this.message});
}

class NetworkException implements Exception {
  final String message;
  const NetworkException({required this.message});
}

class UnauthorizedException implements Exception {
  final String message;
  const UnauthorizedException({required this.message});
}
EOF
info "core/error/exceptions.dart"

# ---------- Dio Client ----------
cat > lib/core/network/dio_client.dart << 'EOF'
import 'package:dio/dio.dart';
import '../constants/app_constants.dart';

class DioClient {
  static final DioClient _instance = DioClient._internal();
  factory DioClient() => _instance;
  DioClient._internal();

  late final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  )..interceptors.addAll([
      _AuthInterceptor(),
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        logPrint: (log) => print(log),
      ),
    ]);

  Dio get dio => _dio;
}

class _AuthInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Attach token:
    // final token = sl<StorageService>().getSecure(AppConstants.tokenKey);
    // if (token != null) options.headers['Authorization'] = 'Bearer $token';
    super.onRequest(options, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      // Handle token expiry — redirect to login
    }
    super.onError(err, handler);
  }
}
EOF
info "core/network/dio_client.dart"

# ---------- Storage Service ----------
cat > lib/core/storage/storage_service.dart << 'EOF'
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  late SharedPreferences _prefs;
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Shared Preferences ──────────────────────────────
  Future<void> setString(String key, String value) async =>
      _prefs.setString(key, value);
  String? getString(String key) => _prefs.getString(key);

  Future<void> setBool(String key, bool value) async =>
      _prefs.setBool(key, value);
  bool? getBool(String key) => _prefs.getBool(key);

  Future<void> remove(String key) async => _prefs.remove(key);
  Future<void> clearAll() async => _prefs.clear();

  // ── Secure Storage ───────────────────────────────────
  Future<void> setSecure(String key, String value) async =>
      _secure.write(key: key, value: value);
  Future<String?> getSecure(String key) async => _secure.read(key: key);
  Future<void> removeSecure(String key) async => _secure.delete(key: key);
  Future<void> clearSecure() async => _secure.deleteAll();
}
EOF
info "core/storage/storage_service.dart"

# ---------- Constants ----------
cat > lib/core/constants/app_constants.dart << 'EOF'
class AppConstants {
  AppConstants._();

  static const String appName = 'My App';                         // 👈 Change
  static const String baseUrl = 'https://your-api.com/api/v1';   // 👈 Change

  // Storage keys
  static const String tokenKey = 'auth_token';
  static const String userKey  = 'user_data';
  static const String themeKey = 'app_theme';

  // API Endpoints — add yours here
  // static const String loginEndpoint   = '/auth/login';
  // static const String refreshEndpoint = '/auth/refresh';
}
EOF
info "core/constants/app_constants.dart"

# ---------- Theme ----------
cat > lib/core/theme/app_theme.dart << 'EOF'
import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color primary = Colors.blue; // 👈 Change to your brand color

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
      );
}
EOF
info "core/theme/app_theme.dart"

# ---------- Router ----------
cat > lib/core/router/app_router.dart << 'EOF'
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppRouter {
  AppRouter._();

  static final GoRouter router = GoRouter(
    initialLocation: '/',
    debugLogDiagnostics: true,
    routes: [
      GoRoute(
        path: '/',
        name: 'home',
        builder: (context, state) => const Scaffold(
          body: Center(child: Text('🚀 Ready to build!')),
        ),
      ),
      // Add routes here:
      // GoRoute(
      //   path: '/login',
      //   name: 'login',
      //   builder: (context, state) => const LoginPage(),
      // ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('404 — ${state.error}')),
    ),
  );
}
EOF
info "core/router/app_router.dart"

# ---------- Dependency Injection ----------
cat > lib/core/di/injection.dart << 'EOF'
import 'package:get_it/get_it.dart';
import '../network/dio_client.dart';
import '../storage/storage_service.dart';

final GetIt sl = GetIt.instance;

Future<void> setupDependencies() async {

  // ── Core ─────────────────────────────────────────────
  sl.registerLazySingleton<DioClient>(() => DioClient());
  sl.registerLazySingleton<StorageService>(() => StorageService());

  // ── Features ─────────────────────────────────────────
  // Uncomment and add as you build features:
  //
  // sl.registerLazySingleton<AuthRemoteDataSource>(
  //   () => AuthRemoteDataSourceImpl(sl<DioClient>().dio),
  // );
  // sl.registerLazySingleton<AuthRepository>(
  //   () => AuthRepositoryImpl(sl()),
  // );
  // sl.registerFactory<AuthBloc>(() => AuthBloc(sl()));
}
EOF
info "core/di/injection.dart"

# ---------- UseCase base class ----------
cat > lib/core/utils/usecase.dart << 'EOF'
abstract class UseCase<Type, Params> {
  Future<Type> call(Params params);
}

/// Use when a UseCase needs no parameters
class NoParams {}
EOF
info "core/utils/usecase.dart"

# ---------- main.dart ----------
cat > lib/main.dart << 'EOF'
import 'package:flutter/material.dart';
import 'core/constants/app_constants.dart';
import 'core/di/injection.dart';
import 'core/router/app_router.dart';
import 'core/storage/storage_service.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await StorageService().init();   // init storage
  await setupDependencies();       // register all dependencies

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: AppRouter.router,
    );
  }
}
EOF
info "main.dart"

# Clean default test file
echo "void main() {}" > test/widget_test.dart

success "All core files created"

# ============================================================
# STEP 5 — Final flutter pub get & open VS Code
# ============================================================
step "Finalizing..."

flutter pub get > /dev/null || error "flutter pub get failed"
success "Dependencies resolved"

if command -v code &> /dev/null; then
  code .
  success "Opened in VS Code"
else
  info "VS Code not found — open the folder manually"
fi

# ---------- Done ----------
echo -e "\n${CYAN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}${BOLD}║   🎉 $PROJECT_NAME is ready!${NC}"
echo -e "${CYAN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo -e ""
echo -e "  ${BOLD}📁 Location:${NC} $(pwd)"
echo -e ""
echo -e "  ${BOLD}Only 2 things to configure:${NC}"
echo -e "  1. ${CYAN}lib/core/constants/app_constants.dart${NC}  → set appName & baseUrl"
echo -e "  2. ${CYAN}lib/core/router/app_router.dart${NC}        → add your routes"
echo -e ""
echo -e "  ${BOLD}To add a new feature:${NC}"
echo -e "  lib/features/<feature>/"
echo -e "  ├── data/"
echo -e "  │   ├── datasources/   API calls & local cache"
echo -e "  │   ├── models/        JSON ↔ Dart models"
echo -e "  │   └── repositories/  Implementations"
echo -e "  ├── domain/"
echo -e "  │   ├── entities/      Pure Dart objects"
echo -e "  │   ├── repositories/  Abstract contracts"
echo -e "  │   └── usecases/      Business logic"
echo -e "  └── presentation/"
echo -e "      ├── bloc/          Cubit / Bloc"
echo -e "      ├── pages/         Screens"
echo -e "      └── widgets/       Reusable UI"
echo -e ""
echo -e "  ${GREEN}flutter run${NC}"
echo -e ""
