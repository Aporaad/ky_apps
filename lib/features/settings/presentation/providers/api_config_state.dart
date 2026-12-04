import '../../data/repositories/api_config_repository.dart';

/// حالة شاشة وإدارة إعدادات الـ API
class ApiConfigState {
  final String activeApiUrl;
  final String localApiUrl;
  final String internetApiUrl;
  final bool useLocalUrl;
  final bool isLoading;
  final bool isTesting;
  final bool isTestingLocal;
  final bool isTestingInternet;
  final bool isSaving;
  final ApiConnectionTestResult? testResult;
  final ApiConnectionTestResult? localTestResult;
  final ApiConnectionTestResult? internetTestResult;
  final String? errorMessage;
  final String? successMessage;

  const ApiConfigState({
    required this.activeApiUrl,
    this.localApiUrl = '',
    this.internetApiUrl = '',
    this.useLocalUrl = false,
    this.isLoading = false,
    this.isTesting = false,
    this.isTestingLocal = false,
    this.isTestingInternet = false,
    this.isSaving = false,
    this.testResult,
    this.localTestResult,
    this.internetTestResult,
    this.errorMessage,
    this.successMessage,
  });

  ApiConfigState copyWith({
    String? activeApiUrl,
    String? localApiUrl,
    String? internetApiUrl,
    bool? useLocalUrl,
    bool? isLoading,
    bool? isTesting,
    bool? isTestingLocal,
    bool? isTestingInternet,
    bool? isSaving,
    ApiConnectionTestResult? Function()? testResult,
    ApiConnectionTestResult? Function()? localTestResult,
    ApiConnectionTestResult? Function()? internetTestResult,
    String? Function()? errorMessage,
    String? Function()? successMessage,
  }) {
    return ApiConfigState(
      activeApiUrl: activeApiUrl ?? this.activeApiUrl,
      localApiUrl: localApiUrl ?? this.localApiUrl,
      internetApiUrl: internetApiUrl ?? this.internetApiUrl,
      useLocalUrl: useLocalUrl ?? this.useLocalUrl,
      isLoading: isLoading ?? this.isLoading,
      isTesting: isTesting ?? this.isTesting,
      isTestingLocal: isTestingLocal ?? this.isTestingLocal,
      isTestingInternet: isTestingInternet ?? this.isTestingInternet,
      isSaving: isSaving ?? this.isSaving,
      testResult: testResult != null ? testResult() : this.testResult,
      localTestResult: localTestResult != null ? localTestResult() : this.localTestResult,
      internetTestResult: internetTestResult != null ? internetTestResult() : this.internetTestResult,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      successMessage: successMessage != null ? successMessage() : this.successMessage,
    );
  }
}
