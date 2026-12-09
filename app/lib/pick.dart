import 'package:image_picker/image_picker.dart';
import 'api.dart';

/// Memilih foto dari galeri. Ukurannya diperkecil supaya cepat diunggah.
/// multiple=true untuk foto produk (maks. 5), false untuk satu foto (bukti bayar).
Future<List<Upload>> pickPhotos({bool multiple = true, String field = 'images[]'}) async {
  final picker = ImagePicker();
  List<XFile> files;
  if (multiple) {
    files = await picker.pickMultiImage(imageQuality: 80, maxWidth: 1280);
  } else {
    final x = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1280);
    files = x == null ? [] : [x];
  }
  return [for (final f in files.take(5)) Upload(field, f.name, await f.readAsBytes())];
}