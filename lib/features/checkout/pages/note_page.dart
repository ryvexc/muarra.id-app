import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:muarra_app_v1/core/constants/app_colors.dart';
import 'package:muarra_app_v1/features/auth/services/auth_service.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ReceiptItem {
  final String name;
  final int quantity;
  final int price;

  const ReceiptItem({
    required this.name,
    required this.quantity,
    required this.price,
  });

  int get total => quantity * price;
}

class ReceiptData {
  final String orderNumber;
  final String customerName;
  final DateTime date;
  final List<ReceiptItem> items;
  final int subtotal;
  final int discount;
  final int total;
  final String paymentMethod;
  final String tenantName;
  final String branchName;
  final String cashierId;
  final String cashierName;

  const ReceiptData({
    required this.orderNumber,
    required this.customerName,
    required this.date,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.paymentMethod,
    this.tenantName = 'MUARRA',
    this.branchName = 'MAIN BRANCH',
    this.cashierId = '99',
    this.cashierName = 'LARA',
  });
}

class NotePage extends StatefulWidget {
  final ReceiptData receipt;
  final VoidCallback onFinished;

  const NotePage({super.key, required this.receipt, required this.onFinished});

  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  // ============================================================
  // PRINT CONFIGURATION
  // ============================================================

  static const double paperWidthMm = 80.0;
  static const double fontSize = 10.0;
  static const double printableMarginMm = 3.0;

  static const int defaultCashierCopies = 2;

  double get receiptLineHeightMm => fontSize * 0.42;

  double get printableWidthMm => paperWidthMm - (printableMarginMm * 2);

  // ============================================================
  // PRINTER STATE
  // ============================================================

  List<Printer> printers = [];

  Printer? selectedCashierPrinter;
  Printer? selectedKitchenPrinter;

  bool isLoadingPrinters = true;
  bool isPrinting = false;
  bool isPrinted = false;

  String? errorMessage;

  late final TextEditingController copiesController;

  int cashierCopies = defaultCashierCopies;

  @override
  void initState() {
    super.initState();

    copiesController = TextEditingController(
      text: defaultCashierCopies.toString(),
    );

    _loadPrinters();
  }

  @override
  void dispose() {
    copiesController.dispose();
    super.dispose();
  }

  // ============================================================
  // GENERAL HELPERS
  // ============================================================

  String get currency {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(0).replaceAll('0', '');
  }

  String formatCurrency(int value) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(value);
  }

  String _receiptMoney(int value) {
    return NumberFormat('#,##0', 'id_ID').format(value);
  }

  // ============================================================
  // PRINTER DISCOVERY
  // ============================================================

  Future<void> _loadPrinters() async {
    setState(() {
      isLoadingPrinters = true;
      errorMessage = null;
    });

    try {
      final result = await Printing.listPrinters();

      if (!mounted) return;

      setState(() {
        printers = result;

        selectedCashierPrinter = _findPreviousPrinter(
          result,
          selectedCashierPrinter,
        );

        selectedKitchenPrinter = _findPreviousPrinter(
          result,
          selectedKitchenPrinter,
        );

        if (printers.isNotEmpty) {
          selectedCashierPrinter ??= printers.firstWhere(
            (p) => p.isDefault,
            orElse: () => printers.first,
          );
        }

        isLoadingPrinters = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingPrinters = false;
        errorMessage = 'Unable to detect printers.';
      });
    }
  }

  Printer? _findPreviousPrinter(
    List<Printer> availablePrinters,
    Printer? previousPrinter,
  ) {
    if (previousPrinter == null) return null;

    for (final printer in availablePrinters) {
      if (printer.url == previousPrinter.url) {
        return printer;
      }
    }

    return null;
  }

  // ============================================================
  // PRINT RECEIPTS
  // ============================================================

  Future<void> _printReceipt() async {
    if (selectedCashierPrinter == null) {
      setState(() {
        errorMessage = 'Please select a cashier printer.';
      });
      return;
    }

    if (selectedKitchenPrinter == null) {
      setState(() {
        errorMessage = 'Please select a kitchen printer.';
      });
      return;
    }

    final copies = int.tryParse(copiesController.text.trim());

    if (copies == null || copies < 1) {
      setState(() {
        errorMessage = 'Number of cashier copies must be at least 1.';
      });
      return;
    }

    cashierCopies = copies;

    setState(() {
      isPrinting = true;
      isPrinted = false;
      errorMessage = null;
    });

    try {
      // Get currently logged-in staff.
      final user = await AuthService().getMe();

      final tenant = user['tenant'];
      final branch = user['branch'];

      final tenantName = tenant is Map
          ? tenant['name']?.toString() ?? 'MUARRA'
          : 'MUARRA';

      final branchName = branch is Map
          ? branch['name']?.toString() ?? 'MAIN BRANCH'
          : 'MAIN BRANCH';

      // Generate cashier receipt.
      final cashierPdf = await _generateReceiptPdf(
        kitchenReceipt: false,
        tenantName: tenantName,
        branchName: branchName,
        user: user,
      );

      // Generate kitchen receipt.
      final kitchenPdf = await _generateReceiptPdf(
        kitchenReceipt: true,
        tenantName: tenantName,
        branchName: branchName,
        user: user,
      );

      final heightMm = _calculateReceiptHeight(kitchenReceipt: false);

      final format = PdfPageFormat(
        paperWidthMm * PdfPageFormat.mm,
        heightMm * PdfPageFormat.mm,
        marginLeft: 0,
        marginRight: 0,
        marginTop: 0,
        marginBottom: 0,
      );

      // First cashier copy and kitchen receipt are sent together.
      final firstBatch = await Future.wait([
        _sendToPrinter(
          selectedCashierPrinter!,
          cashierPdf,
          format,
          'Muarra Cashier Receipt',
        ),
        _sendToPrinter(
          selectedKitchenPrinter!,
          kitchenPdf,
          format,
          'Muarra Kitchen Receipt',
        ),
      ]);

      if (firstBatch.any((success) => !success)) {
        throw Exception('One or more printers failed.');
      }

      // Additional copies are only sent to the cashier printer.
      for (var i = 1; i < cashierCopies; i++) {
        final success = await _sendToPrinter(
          selectedCashierPrinter!,
          cashierPdf,
          format,
          'Muarra Cashier Receipt - Copy ${i + 1}',
        );

        if (!success) {
          throw Exception('Cashier printer failed.');
        }
      }

      if (!mounted) return;

      setState(() {
        isPrinted = true;
        isPrinting = false;
      });

      await Future.delayed(const Duration(milliseconds: 900));

      if (mounted) {
        widget.onFinished();
      }
    } catch (e, stackTrace) {
      debugPrint('Print error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        isPrinting = false;
        errorMessage = 'Printing failed. Check both printer connections.';
      });
    }
  }

  Future<bool> _sendToPrinter(
    Printer printer,
    Uint8List pdfBytes,
    PdfPageFormat format,
    String documentName,
  ) async {
    return await Printing.directPrintPdf(
      printer: printer,
      name: documentName,
      format: format,
      dynamicLayout: false,
      onLayout: (_) async => pdfBytes,
    );
  }

  // ============================================================
  // RECEIPT TEXT HELPERS
  // ============================================================

  List<String> _wrapReceiptText(String text, int width) {
    if (text.isEmpty) return [''];
    if (width <= 0) return [text];

    final words = text.split(' ');
    final lines = <String>[];
    var current = '';

    for (final word in words) {
      if (word.length > width) {
        if (current.isNotEmpty) {
          lines.add(current);
          current = '';
        }

        for (var i = 0; i < word.length; i += width) {
          final end = (i + width < word.length) ? i + width : word.length;

          final part = word.substring(i, end);

          if (end == word.length) {
            current = part;
          } else {
            lines.add(part);
          }
        }

        continue;
      }

      final candidate = current.isEmpty ? word : '$current $word';

      if (candidate.length > width && current.isNotEmpty) {
        lines.add(current);
        current = word;
      } else {
        current = candidate;
      }
    }

    if (current.isNotEmpty) {
      lines.add(current);
    }

    return lines;
  }

  String _fitReceiptText(String text, int width) {
    if (text.length <= width) return text;
    if (width <= 1) return text.substring(0, width);

    return '${text.substring(0, width - 1)}…';
  }

  // ============================================================
  // RECEIPT COLUMN CALCULATION
  // ============================================================

  int _receiptCharsPerLine = 0;
  int _receiptNameWidth = 0;
  int _receiptQtyWidth = 0;
  int _receiptPriceWidth = 0;
  int _receiptTotalWidth = 0;

  void _calculateReceiptColumns() {
    final widthPoints = printableWidthMm * PdfPageFormat.mm;

    _receiptCharsPerLine = (widthPoints / (fontSize * 0.6)).floor();

    _receiptQtyWidth = 2;
    _receiptPriceWidth = 9;
    _receiptTotalWidth = 9;

    _receiptNameWidth =
        _receiptCharsPerLine -
        _receiptQtyWidth -
        _receiptPriceWidth -
        _receiptTotalWidth -
        3;

    if (_receiptNameWidth < 5) {
      _receiptQtyWidth = 2;
      _receiptPriceWidth = 8;
      _receiptTotalWidth = 8;

      _receiptNameWidth =
          _receiptCharsPerLine -
          _receiptQtyWidth -
          _receiptPriceWidth -
          _receiptTotalWidth -
          3;
    }

    if (_receiptNameWidth < 1) {
      _receiptNameWidth = 1;
    }
  }

  String _receiptRightRow(String label, int value) {
    final amount = _receiptMoney(value);
    final leftWidth = _receiptCharsPerLine - amount.length;

    return '${label.padLeft(leftWidth)}$amount';
  }

  // ============================================================
  // RECEIPT HEIGHT CALCULATION
  // ============================================================

  double _calculateReceiptHeight({required bool kitchenReceipt}) {
    _calculateReceiptColumns();

    int lines = 0;

    lines += 2; // Header
    lines += 1; // Divider
    lines += 1; // Date and cashier/order
    lines += 1; // Divider

    for (final item in widget.receipt.items) {
      lines += _wrapReceiptText(item.name, _receiptCharsPerLine).length;

      lines += 1; // Quantity or quantity/price/total
    }

    lines += 1; // Divider

    if (!kitchenReceipt) {
      lines += 2; // Subtotal and total

      if (widget.receipt.discount > 0) {
        lines += 1;
      }

      lines += 1; // Divider
      lines += 1; // Payment

      lines += _wrapReceiptText(
        'For     : ${widget.receipt.customerName}',
        _receiptCharsPerLine,
      ).length;
    }

    lines += 1; // Blank spacing
    lines += 2; // Footer

    return lines * receiptLineHeightMm + 4;
  }

  // ============================================================
  // PDF GENERATION
  // ============================================================

  Future<Uint8List> _generateReceiptPdf({
    required bool kitchenReceipt,
    required String tenantName,
    required String branchName,
    required Map<String, dynamic> user,
  }) async {
    final receipt = widget.receipt;
    final pdf = pw.Document();

    _calculateReceiptColumns();

    // Physical page width stays at 80 mm.
    final pageWidth = paperWidthMm * PdfPageFormat.mm;

    // Actual content width excludes left/right margins.
    final contentWidth = printableWidthMm * PdfPageFormat.mm;

    final height =
        _calculateReceiptHeight(kitchenReceipt: kitchenReceipt) *
        PdfPageFormat.mm;

    final format = PdfPageFormat(
      pageWidth,
      height,
      marginLeft: 0,
      marginRight: 0,
      marginTop: 0,
      marginBottom: 0,
    );

    final normal = pw.TextStyle(
      font: pw.Font.courierBold(),
      fontSize: fontSize,
    );

    final bold = pw.TextStyle(font: pw.Font.courierBold(), fontSize: fontSize);

    pw.Widget txt(
      String text, {
      bool boldText = false,
      pw.TextAlign align = pw.TextAlign.left,
    }) {
      return pw.Container(
        width: contentWidth,
        child: pw.Text(
          text,
          textAlign: align,
          style: (boldText ? bold : normal).copyWith(
            lineSpacing: fontSize * 0.15,
          ),
          maxLines: 1,
        ),
      );
    }

    final separator = '-' * _receiptCharsPerLine;

    final dateText = DateFormat(
      'dd.MM.yy-HH:mm/ss',
    ).format(receipt.date.toLocal());

    final cashierName = user['name']?.toString() ?? 'CASHIER';

    final cashierOrder =
        '${user['id']}/${cashierName.split(' ').first.toUpperCase()}/${receipt.orderNumber}';

    final content = <pw.Widget>[
      // Tenant and branch.
      txt(
        '$tenantName - $branchName',
        boldText: true,
        align: pw.TextAlign.center,
      ),

      txt(
        kitchenReceipt ? 'KITCHEN ORDER' : 'Thank you for your purchase!',
        align: pw.TextAlign.center,
      ),

      txt(separator),

      // Date and cashier/order identity.
      pw.Container(
        width: contentWidth,
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(dateText, style: normal),
            pw.Text(cashierOrder, style: normal),
          ],
        ),
      ),

      txt(separator),

      // Items.
      ...receipt.items.map((item) {
        final nameLines = _wrapReceiptText(item.name, _receiptCharsPerLine);

        if (kitchenReceipt) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              ...nameLines.map((line) => txt(line, boldText: true)),
              txt('Qty: ${item.quantity}'),
            ],
          );
        }

        final qty = item.quantity.toString();
        final price = _receiptMoney(item.price);
        final total = _receiptMoney(item.total);

        final detailLeft = '$qty  $price';

        final spacing = _receiptCharsPerLine - detailLeft.length - total.length;

        final detail = '$detailLeft${' ' * (spacing > 0 ? spacing : 1)}$total';

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ...nameLines.map((line) => txt(line, boldText: true)),
            txt(detail),
          ],
        );
      }),

      txt(separator),

      // Cashier-only information.
      if (!kitchenReceipt) ...[
        txt(_receiptRightRow('Subtotal ', receipt.subtotal)),

        if (receipt.discount > 0)
          txt(_receiptRightRow('Discount ', receipt.discount)),

        txt(_receiptRightRow('TOTAL ', receipt.total), boldText: true),

        txt(separator),

        txt('Paid by : ${receipt.paymentMethod}'),

        ..._wrapReceiptText(
          'For     : ${receipt.customerName}',
          _receiptCharsPerLine,
        ).map((line) => txt(line)),
      ],

      // Footer.
      txt('\n'),

      txt('Thank you & see you again!', align: pw.TextAlign.center),

      txt('Powered by Muarra', align: pw.TextAlign.center),
    ];

    pdf.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (context) {
          return pw.Container(
            width: pageWidth,
            padding: pw.EdgeInsets.symmetric(
              horizontal: printableMarginMm * PdfPageFormat.mm,
            ),
            alignment: pw.Alignment.topLeft,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: content,
            ),
          );
        },
      ),
    );

    final bytes = await pdf.save();

    debugPrint('Receipt type: ${kitchenReceipt ? 'Kitchen' : 'Cashier'}');
    debugPrint('Paper width: $paperWidthMm mm');
    debugPrint('Printable width: $printableWidthMm mm');
    debugPrint(
      'Paper height: ${_calculateReceiptHeight(kitchenReceipt: kitchenReceipt)} mm',
    );
    debugPrint('Font size: $fontSize pt');
    debugPrint('Characters per line: $_receiptCharsPerLine');

    return bytes;
  }

  // ============================================================
  // PAGE UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final receipt = widget.receipt;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  _buildHeader(),
                  const SizedBox(height: 24),

                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildReceiptPreview(receipt)),

                        const SizedBox(width: 24),

                        SizedBox(width: 340, child: _buildPrinterPanel()),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (isPrinting || isPrinted) _buildPrintingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF16A34A),
            size: 26,
          ),
        ),

        const SizedBox(width: 14),

        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment successful',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111318),
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Your order is complete. Would you like to print the receipt?',
                style: TextStyle(color: Color(0xFF858B98)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // RECEIPT PREVIEW
  // ============================================================

  Widget _buildReceiptPreview(ReceiptData receipt) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: 360,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              const Text(
                'MUARRA',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),

              const SizedBox(height: 4),

              const Text(
                'Thank you for your purchase!',
                style: TextStyle(color: Color(0xFF858B98)),
              ),

              const SizedBox(height: 20),

              const Divider(),

              _receiptDetail('Order', receipt.orderNumber),
              _receiptDetail('Customer', receipt.customerName),

              _receiptDetail(
                'Date',
                DateFormat('dd MMM yyyy, HH:mm').format(receipt.date),
              ),

              const Divider(height: 24),

              ...receipt.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),

                          Text(formatCurrency(item.total)),
                        ],
                      ),

                      const SizedBox(height: 4),

                      Row(
                        children: [
                          Text(
                            '${item.quantity} × ${formatCurrency(item.price)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF858B98),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(height: 24),

              _receiptSummary('Subtotal ', receipt.subtotal),

              if (receipt.discount > 0)
                _receiptSummary(
                  'Discount',
                  -receipt.discount,
                  color: const Color(0xFF16A34A),
                ),

              const Divider(height: 24),

              _receiptSummary('Total ', receipt.total, bold: true),

              const SizedBox(height: 16),

              _receiptDetail('Payment', receipt.paymentMethod),

              const SizedBox(height: 20),

              const Divider(),

              const Text(
                'Thank you & see you again!',
                style: TextStyle(fontSize: 12, color: Color(0xFF858B98)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _receiptDetail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 75,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF858B98), fontSize: 12),
            ),
          ),

          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _receiptSummary(
    String label,
    int value, {
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              fontSize: bold ? 15 : 13,
            ),
          ),

          Text(
            formatCurrency(value.abs()),
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
              fontSize: bold ? 20 : 13,
              color: color ?? (value < 0 ? const Color(0xFF16A34A) : null),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PRINTER PANEL
  // ============================================================

  Widget _buildPrinterPanel() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Printer configuration',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),

          const SizedBox(height: 6),

          const Text(
            'Configure cashier and kitchen printers.',
            style: TextStyle(fontSize: 12, color: Color(0xFF858B98)),
          ),

          const SizedBox(height: 20),

          if (isLoadingPrinters)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (printers.isEmpty)
            _noPrintersFound()
          else ...[
            _printerDropdown(
              label: 'Cashier printer',
              value: selectedCashierPrinter,
              onChanged: (printer) {
                setState(() {
                  selectedCashierPrinter = printer;
                  errorMessage = null;
                });
              },
            ),

            const SizedBox(height: 16),

            _printerDropdown(
              label: 'Kitchen printer',
              value: selectedKitchenPrinter,
              onChanged: (printer) {
                setState(() {
                  selectedKitchenPrinter = printer;
                  errorMessage = null;
                });
              },
            ),
          ],

          const SizedBox(height: 18),

          const Text(
            'Cashier receipt copies',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),

          const SizedBox(height: 8),

          TextField(
            controller: copiesController,
            enabled: !isPrinting,
            keyboardType: TextInputType.number,
            onChanged: (value) {
              final parsed = int.tryParse(value);

              if (parsed != null && parsed >= 1) {
                cashierCopies = parsed;
              }
            },
            decoration: InputDecoration(
              hintText: 'Number of copies',
              suffixText: 'copies',
              prefixIcon: const Icon(Icons.copy_rounded, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Kitchen receipt will always be printed once.',
            style: TextStyle(fontSize: 11, color: Color(0xFF858B98)),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: isLoadingPrinters || isPrinting ? null : _loadPrinters,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh devices'),
            ),
          ),

          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            _errorBox(),
          ],

          const Spacer(),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed:
                  selectedCashierPrinter == null ||
                      selectedKitchenPrinter == null ||
                      isPrinting
                  ? null
                  : _printReceipt,
              icon: const Icon(Icons.print_rounded),
              label: const Text('Print Receipt'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.primaryColor.withValues(
                  alpha: 0.3,
                ),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: isPrinting ? null : widget.onFinished,
              child: const Text(
                'Skip receipt',
                style: TextStyle(color: Color(0xFF858B98)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _printerDropdown({
    required String label,
    required Printer? value,
    required ValueChanged<Printer?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),

        const SizedBox(height: 8),

        DropdownButtonFormField<Printer>(
          key: ValueKey('$label-${value?.url}'),
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Select printer',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: printers.map((printer) {
            return DropdownMenuItem<Printer>(
              value: printer,
              child: Text(printer.name, overflow: TextOverflow.ellipsis),
            );
          }).toList(),
          onChanged: isPrinting ? null : onChanged,
        ),
      ],
    );
  }

  Widget _noPrintersFound() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        children: [
          Icon(Icons.print_disabled_rounded, color: Color(0xFFEA580C)),

          SizedBox(height: 8),

          Text(
            'No printers detected',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),

          SizedBox(height: 4),

          Text(
            'Connect your printers to enable printing.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF858B98)),
          ),
        ],
      ),
    );
  }

  Widget _errorBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              errorMessage!,
              style: const TextStyle(fontSize: 12, color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PRINTING OVERLAY
  // ============================================================

  Widget _buildPrintingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.white.withValues(alpha: 0.96),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Icon(
                  isPrinted ? Icons.check_rounded : Icons.print_rounded,
                  size: 44,
                  color: isPrinted
                      ? const Color(0xFF16A34A)
                      : AppColors.primaryColor,
                ),
              ),

              const SizedBox(height: 24),

              Text(
                isPrinted ? 'Receipts printed!' : 'Printing receipts...',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                isPrinted
                    ? 'Returning to menu...'
                    : 'Printing cashier and kitchen receipts.',
                style: const TextStyle(color: Color(0xFF858B98)),
              ),

              if (!isPrinted) ...[
                const SizedBox(height: 24),

                const SizedBox(width: 220, child: LinearProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
