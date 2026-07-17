import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../models/menu_item.dart';
import '../services/api_client.dart';

abstract class MenuRepository {
  Future<List<MenuItem>> listAvailable();
  Future<List<MenuItem>> listAllForAdmin();
  Future<MenuItem> create({
    required String name,
    required double price,
    String? description,
    String? imageUrl,
    String? category,
    bool available = true,
    int stock = 0,
    int lowStockThreshold = 5,
  });
  Future<MenuItem> update(String id, Map<String, dynamic> patch);
  Future<void> delete(String id);

  /// Upload a local image file. Returns the relative URL to store on the
  /// item (`/uploads/...`). Optional end-to-end — leave the field null to
  /// skip an image. Pass the picker-reported [filename] / [mimeType] so the
  /// multipart part carries a correct content-type (some Android image
  /// pickers hand back a cached path with no extension, which otherwise
  /// makes multer reject the upload as a non-image).
  Future<String> uploadImage(File file, {String? filename, String? mimeType});
}

class HttpMenuRepository implements MenuRepository {
  HttpMenuRepository(this._api);
  final ApiClient _api;

  Future<List<MenuItem>> _fetch(String path) async {
    final res = await _api.get(path);
    final items = (res['items'] as List).cast<Map<String, dynamic>>();
    return items.map(MenuItem.fromJson).toList();
  }

  @override
  Future<List<MenuItem>> listAvailable() => _fetch('/api/menu');

  @override
  Future<List<MenuItem>> listAllForAdmin() => _fetch('/api/menu/admin');

  @override
  Future<MenuItem> create({
    required String name,
    required double price,
    String? description,
    String? imageUrl,
    String? category,
    bool available = true,
    int stock = 0,
    int lowStockThreshold = 5,
  }) async {
    final res = await _api.post('/api/menu/admin', body: {
      'name': name,
      'price': price,
      if (description != null) 'description': description,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (category != null) 'category': category,
      'available': available,
      'stock': stock,
      'lowStockThreshold': lowStockThreshold,
    });
    return MenuItem.fromJson(Map<String, dynamic>.from(res['item']));
  }

  @override
  Future<MenuItem> update(String id, Map<String, dynamic> patch) async {
    final res = await _api.patch('/api/menu/admin/$id', body: patch);
    return MenuItem.fromJson(Map<String, dynamic>.from(res['item']));
  }

  @override
  Future<void> delete(String id) async {
    await _api.delete('/api/menu/admin/$id');
  }

  @override
  Future<String> uploadImage(File file, {String? filename, String? mimeType}) async {
    final token = await _api.tokenProvider();
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}/api/menu/admin/upload-image'),
    );
    if (token != null) req.headers['authorization'] = 'Bearer $token';
    req.files.add(await http.MultipartFile.fromPath(
      'image',
      file.path,
      filename: (filename != null && filename.isNotEmpty) ? filename : 'image.jpg',
      contentType: MediaType.parse(mimeType ?? 'image/jpeg'),
    ));
    final streamed = await req.send().timeout(const Duration(seconds: 20));
    final body = await http.Response.fromStream(streamed);
    if (body.statusCode < 200 || body.statusCode >= 300) {
      throw StateError('Image upload failed (HTTP ${body.statusCode}): ${body.body}');
    }
    final json = jsonDecode(body.body) as Map<String, dynamic>;
    return json['imageUrl'] as String;
  }
}
