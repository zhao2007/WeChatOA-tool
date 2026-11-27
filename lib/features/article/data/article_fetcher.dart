import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/app_failure.dart';

/// 负责把文章页 HTML 抓下来。
///
/// 两个坑：
/// 1. 微信对 UA 有要求，非微信 UA 有时返回精简页，正文图片会缺失；
/// 2. 页面编码声明偶尔缺失，统一按 UTF-8 解码并对损坏字节容错。
class ArticleFetcher {
  ArticleFetcher(this._dio);

  final Dio _dio;

  /// 首轮用微信移动端 UA（正文结构最完整）。
  /// 被风控拦下后换桌面浏览器 UA 重试：微信对两者的校验策略不同，
  /// 换一套请求特征往往能直接拿到正文。
  static Options _buildOptions({required bool alternateProfile}) => Options(
        responseType: ResponseType.bytes,
        followRedirects: true,
        maxRedirects: 6,
        validateStatus: (status) =>
            status != null && status >= 200 && status < 400,
        headers: {
          'User-Agent': alternateProfile
              ? AppConstants.desktopUserAgent
              : AppConstants.mobileUserAgent,
          'Referer': AppConstants.wechatReferer,
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8',
          'Accept-Language': 'zh-CN,zh;q=0.9',
          'Connection': 'keep-alive',
          if (alternateProfile) ...{
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
            'Upgrade-Insecure-Requests': '1',
            'Sec-Fetch-Dest': 'document',
            'Sec-Fetch-Mode': 'navigate',
            'Sec-Fetch-Site': 'none',
          },
        },
      );

  Future<String> fetchHtml(String url, {bool alternateProfile = false}) async {
    try {
      final response = await _dio.get<List<int>>(
        url,
        options: _buildOptions(alternateProfile: alternateProfile),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw AppFailure.network('服务器返回了空页面');
      }
      return utf8.decode(bytes, allowMalformed: true);
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  /// 图片下载带 Referer，部分 CDN 节点仍会校验来源。
  Future<List<int>> fetchBytes(String url) async {
    try {
      final response = await _dio.get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          validateStatus: (status) =>
              status != null && status >= 200 && status < 400,
          headers: const {
            'User-Agent': AppConstants.desktopUserAgent,
            'Referer': AppConstants.wechatReferer,
            'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
          },
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw AppFailure.network('图片下载失败：响应为空');
      }
      return bytes;
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  AppFailure _mapDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return AppFailure.network('请求超时，微信服务器响应较慢');
      case DioExceptionType.connectionError:
        return AppFailure.network('无法连接网络，请检查 Wi-Fi 或移动数据');
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        if (status == 404) return AppFailure.deleted();
        if (status == 403) return AppFailure.blocked();
        if (status == 429) return AppFailure.network('请求过于频繁，稍后再试');
        return AppFailure.network('服务器返回 $status');
      case DioExceptionType.cancel:
        return const AppFailure(kind: FailureKind.network, message: '请求已取消');
      default:
        return AppFailure.network(error.message ?? '网络异常');
    }
  }
}
