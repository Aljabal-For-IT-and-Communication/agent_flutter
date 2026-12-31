import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app/common/routes/names.dart';
import 'package:app/common/values/values.dart';
import 'package:app/common/widgets/app_notification.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:app/global.dart';
import 'package:app/common/utils/i18n.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:app/common/services/device_authorization_session.dart';

class HttpUtil {
  static HttpUtil _instance = HttpUtil._internal();
  static bool _isShowingUpdateDialog = false;
  factory HttpUtil() => _instance;

  late Dio dio;
  CancelToken cancelToken = new CancelToken();

  HttpUtil._internal() {
    BaseOptions options = BaseOptions(
      baseUrl: SERVER_API_URL,
      connectTimeout: const Duration(seconds: 50),
      receiveTimeout: const Duration(seconds: 30),
      headers: {},
      contentType: 'application/json; charset=utf-8',
      responseType: ResponseType.json,
    );

    dio = Dio(options);
    dio.httpClientAdapter = IOHttpClientAdapter();

    // Add interceptors
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        // Do something before request is sent
        return handler.next(options); //continue
      },
      onResponse: (response, handler) {
        // Check for version-outdated response
        if (response.data is Map && response.data['code'] == -2) {
          final serverMessage = response.data['msg']?.toString();
          _showForceUpdateDialog(serverMessage == null
              ? 'Please update the app'.tr()
              : trServerMessage(serverMessage));
        }
        return handler.next(response); // continue
      },
      onError: (DioException e, ErrorInterceptorHandler handler) async {
        ErrorEntity eInfo = createErrorEntity(e);
        await onError(eInfo);
        return handler.next(e); //continue
      },
    ));
  }

  Future<void> onError(ErrorEntity eInfo) async {
    print('error.code -> ' +
        eInfo.code.toString() +
        ', error.message -> ' +
        eInfo.message);
    switch (eInfo.code) {
      case 401:
        await Global.storageService.remove(STORAGE_USER_PROFILE_KEY);
        await Global.storageService.removeUserToken();
        if (Global.navigatorKey.currentContext != null) {
          Navigator.of(Global.navigatorKey.currentContext!)
              .pushNamedAndRemoveUntil(
                  AppRoutes.Sign_in, (Route<dynamic> route) => false);
        }
        AppNotification.show(
          message: trServerMessage("Token expired, do log in again！"),
          type: AppNotificationType.error,
        );
        break;
      default:
        break;
    }
  }

  ErrorEntity createErrorEntity(DioException error) {
    switch (error.type) {
      case DioExceptionType.cancel:
        return ErrorEntity(code: 101, message: "Request to cancel");
      case DioExceptionType.connectionTimeout:
        return ErrorEntity(
            code: 102, message: "request to connection time out");
      case DioExceptionType.sendTimeout:
        return ErrorEntity(code: 103, message: "request to send time out");
      case DioExceptionType.receiveTimeout:
        return ErrorEntity(code: 104, message: "request to receive time out");
      case DioExceptionType.connectionError:
        return ErrorEntity(code: 105, message: "request to connection error");
      case DioExceptionType.badCertificate:
        return ErrorEntity(code: 106, message: "request to bad certificate");
      case DioExceptionType.unknown:
        return ErrorEntity(code: 107, message: "request to unknown");
      case DioExceptionType.badResponse:
        {
          try {
            int errCode =
                error.response != null ? error.response!.statusCode! : -1;
            switch (errCode) {
              case 400:
                return ErrorEntity(
                    code: errCode, message: "request syntax error");
              case 401:
                return ErrorEntity(code: errCode, message: "permission denied");
              case 403:
                return ErrorEntity(
                    code: errCode, message: "The server refuses to execute");
              case 404:
                return ErrorEntity(
                    code: errCode, message: "can not connect to the server");
              case 405:
                return ErrorEntity(
                    code: errCode, message: "request method is forbidden");
              case 500:
                return ErrorEntity(
                    code: errCode, message: "internal server error");
              case 502:
                return ErrorEntity(code: errCode, message: "invalid request");
              case 503:
                return ErrorEntity(code: errCode, message: "server down");
              case 505:
                return ErrorEntity(
                    code: errCode,
                    message: "Does not support HTTP protocol requests");
              default:
                return ErrorEntity(
                    code: errCode,
                    message: error.response != null
                        ? error.response!.statusMessage!
                        : "");
            }
          } on Exception catch (_) {
            return ErrorEntity(code: 108, message: "unknown mistake");
          }
        }
      // default:
      //   {
      //     return ErrorEntity(
      //         code: -1,
      //         message:
      //             error.response != null ? error.response!.statusMessage! : "");
      //   }
    }
  }

  void cancelRequests(CancelToken token) {
    token.cancel("cancelled");
  }

  Map<String, dynamic>? getAuthorizationHeader() {
    var headers = <String, dynamic>{};
    var token = Global.storageService.getUserToken();
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token}';
    }
    var language = Global.storageService.getLanguage();
    headers['Accept-Language'] = language == 'ar' ? 'ar' : 'en';
    headers['X-App-Version'] = VersionNumber;
    final deviceId = Global.storageService.getLoginDeviceId();
    if (deviceId.isNotEmpty) {
      headers['X-Device-ID'] = deviceId;
    }
    return headers;
  }

  static void _showForceUpdateDialog(String message) {
    if (_isShowingUpdateDialog) return;
    final context = Global.navigatorKey.currentContext;
    if (context == null) return;
    _isShowingUpdateDialog = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ForceUpdateDialog(message: message),
    );
  }

  Future post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    // EasyLoading.show(indicator: CircularProgressIndicator(),maskType: EasyLoadingMaskType.clear,dismissOnTap: true);
    Options requestOptions = options ?? Options();
    requestOptions.headers = requestOptions.headers ?? {};
    Map<String, dynamic>? authorization = getAuthorizationHeader();
    if (authorization != null) {
      requestOptions.headers!.addAll(authorization);
    }
    Response response;
    try {
      response = await dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options: requestOptions,
        cancelToken: cancelToken,
      );
    } on DioException catch (error) {
      // A gateway timeout can carry JSON even after commit. Keep the
      // original ID until a successful lookup confirms the outcome.
      final status = error.response?.statusCode;
      final financial = requestOptions.extra?['financialWrite'] == true ||
          const {
            'agent/financial_status',
            'agent/collection_request_status',
            'agent/recharge_coverage_status',
            'agent/recharge_coverage_submit',
          }.contains(path);
      if (financial && (status == null || status == 408 || status >= 500)) {
        rethrow;
      }
      final responseData = error.response?.data;
      if (responseData is Map) {
        final normalized = Map<String, dynamic>.from(responseData);
        await DeviceAuthorizationSession.handleResponse(normalized);
        return normalized;
      }
      rethrow;
    }
    // EasyLoading.dismiss();
    final responseData = response.data;
    if (responseData is Map) {
      final normalized = Map<String, dynamic>.from(responseData);
      await DeviceAuthorizationSession.handleResponse(normalized);
      return normalized;
    }
    return responseData;
  }
}

class ForceUpdateDialog extends StatelessWidget {
  const ForceUpdateDialog({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text('Update Required'.tr()),
        content: Text(message),
      ),
    );
  }
}

// 异常处理
class ErrorEntity implements Exception {
  int code = -1;
  String message = "";
  ErrorEntity({required this.code, required this.message});

  String toString() {
    if (message == "") return "Exception";
    return "Exception: code $code, $message";
  }
}
