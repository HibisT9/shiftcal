import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// Client to bridge GoogleSignIn and GoogleApis.
class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }
}

/// Service to handle Google Drive synchronization.
class GoogleDriveService {
  static final GoogleDriveService instance = GoogleDriveService._();
  GoogleDriveService._();

  // Scopes for Drive access. 
  // 'drive.appdata' is safer as it only allows access to files created by this app.
  static const _scopes = [drive.DriveApi.driveAppdataScope];

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: _scopes,
    // Note: For Web, you MUST provide a clientId here or in the HTML head meta tag.
    // clientId: 'YOUR_CLIENT_ID.apps.googleusercontent.com',
  );

  GoogleSignInAccount? _currentUser;
  drive.DriveApi? _driveApi;

  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null;

  /// Initializes the service by trying to sign in silently.
  Future<void> initialize() async {
    _googleSignIn.onCurrentUserChanged.listen((account) async {
      _currentUser = account;
      if (account != null) {
        final authHeaders = await account.authHeaders;
        final authenticateClient = _GoogleAuthClient(authHeaders);
        _driveApi = drive.DriveApi(authenticateClient);
      } else {
        _driveApi = null;
      }
    });
    await _googleSignIn.signInSilently();
  }

  /// Triggers the Google Sign-In flow.
  Future<GoogleSignInAccount?> signIn() async {
    try {
      return await _googleSignIn.signIn();
    } catch (error) {
      print('GoogleDriveService: Sign-In Error: $error');
      rethrow;
    }
  }

  /// Signs the user out.
  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }

  /// Uploads [jsonContent] to Google Drive's appDataFolder.
  /// Overwrites the file if it already exists.
  Future<bool> uploadBackup(String jsonContent) async {
    final api = _driveApi;
    if (api == null) return false;

    try {
      // 1. Check if the file exists
      final query = "name = '${AppConstants.googleDriveFileName}' and 'appDataFolder' in parents";
      final fileList = await api.files.list(q: query, spaces: 'appDataFolder');
      
      final driveFile = drive.File();
      driveFile.name = AppConstants.googleDriveFileName;
      driveFile.parents = ['appDataFolder'];

      final media = drive.Media(
        Stream.value(utf8.encode(jsonContent)),
        jsonContent.length,
      );

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        // Update existing
        final existingFileId = fileList.files!.first.id!;
        await api.files.update(driveFile, existingFileId, uploadMedia: media);
      } else {
        // Create new
        await api.files.create(driveFile, uploadMedia: media);
      }
      return true;
    } catch (e) {
      print('Upload Error: $e');
      return false;
    }
  }

  /// Downloads the backup file from Google Drive.
  /// Returns the JSON string content, or null if not found/error.
  Future<String?> downloadBackup() async {
    final api = _driveApi;
    if (api == null) return null;

    try {
      final query = "name = '${AppConstants.googleDriveFileName}' and 'appDataFolder' in parents";
      final fileList = await api.files.list(q: query, spaces: 'appDataFolder');

      if (fileList.files == null || fileList.files!.isEmpty) {
        return null; // Not found
      }

      final fileId = fileList.files!.first.id!;
      final drive.Media response = await api.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      final List<int> data = [];
      await for (final chunk in response.stream) {
        data.addAll(chunk);
      }
      return utf8.decode(data);
    } catch (e) {
      print('Download Error: $e');
      return null;
    }
  }
}
