import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../theme/contract_pdf_fonts.dart';

abstract class ContractPdfFontLoader {
  static const serifAsset = 'assets/fonts/PlayfairDisplay.ttf';
  static const regularAsset = 'assets/fonts/Inter-Regular.ttf';
  static const semiBoldAsset = 'assets/fonts/Inter-SemiBold.ttf';

  static Future<ContractPdfFonts> loadFromAssets() async {
    final serif = await rootBundle.load(serifAsset);
    final regular = await rootBundle.load(regularAsset);
    final semiBold = await rootBundle.load(semiBoldAsset);
    return ContractPdfFonts.fromByteData(
      serifData: serif,
      regularData: regular,
      semiBoldData: semiBold,
    );
  }

  static Future<ContractPdfFonts> loadFromProjectFiles({
    String serifPath = serifAsset,
    String regularPath = regularAsset,
    String semiBoldPath = semiBoldAsset,
  }) async {
    final serifBytes = await File(serifPath).readAsBytes();
    final regularBytes = await File(regularPath).readAsBytes();
    final semiBoldBytes = await File(semiBoldPath).readAsBytes();
    return ContractPdfFonts.fromByteData(
      serifData: ByteData.sublistView(serifBytes),
      regularData: ByteData.sublistView(regularBytes),
      semiBoldData: ByteData.sublistView(semiBoldBytes),
    );
  }
}
