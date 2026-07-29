import 'package:flutter/material.dart';
import 'package:farm_gate_app/utils/responsive_text.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ReportDetailScreen extends StatelessWidget {
  final String category;

  const ReportDetailScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final reportRows = _sampleReportRows(category);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(category),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => _printReport(context, reportRows),
            tooltip: 'Generate PDF',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$category Report',
              style: TextStyle(
                fontSize: context.responsiveHeading3,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'A rich summary of the latest $category data, optimized for export and printing.',
              style: TextStyle(
                fontSize: context.responsiveBodyMedium,
                color: Colors.grey[700],
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Report Summary',
                        style: TextStyle(
                          fontSize: context.responsiveBodyLarge,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.separated(
                          itemCount: reportRows.length,
                          separatorBuilder: (_, __) => const Divider(height: 24),
                          itemBuilder: (context, index) {
                            final row = reportRows[index];
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  margin: const EdgeInsets.only(top: 6, right: 12),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.green.shade700,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        row.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: context.responsiveBodyMedium,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        row.value,
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: context.responsiveBodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ElevatedButton.icon(
            onPressed: () => _printReport(context, reportRows),
            icon: const Icon(Icons.print),
            label: const Text('Generate & Print Document'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              minimumSize: const Size.fromHeight(52),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _printReport(BuildContext context, List<_ReportRow> rows) async {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: pdf.PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('FarmGate Report', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Text(category, style: pw.TextStyle(fontSize: 18, color: pdf.PdfColors.grey700)),
                pw.SizedBox(height: 12),
                pw.Text('Generated on ${DateTime.now().toLocal()}', style: pw.TextStyle(fontSize: 10, color: pdf.PdfColors.grey600)),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          pw.TableHelper.fromTextArray(
            headers: ['Metric', 'Value'],
            data: rows.map((row) => [row.title, row.value]).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: pdf.PdfColors.white),
            headerDecoration: pw.BoxDecoration(color: pdf.PdfColors.green900),
            cellAlignment: pw.Alignment.centerLeft,
            oddRowDecoration: pw.BoxDecoration(color: pdf.PdfColors.grey200),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Notes',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'This report was generated from the FarmGate mobile app. Share or print this document for meeting notes, accounting, and operations review.',
            style: pw.TextStyle(fontSize: 12, color: pdf.PdfColors.grey700),
          ),
        ],
      ),
    );

    final bytes = await document.save();
    await Printing.layoutPdf(
      onLayout: (format) async => bytes,
      name: '$category Report',
    );
  }

  List<_ReportRow> _sampleReportRows(String category) {
    switch (category) {
      case 'Products':
        return const [
          _ReportRow(title: 'Total SKUs', value: '42'),
          _ReportRow(title: 'Active Products', value: '31'),
          _ReportRow(title: 'Low Stock Items', value: '8'),
          _ReportRow(title: 'Average Sell Price', value: '₦1,420'),
        ];
      case 'Commitments':
        return const [
          _ReportRow(title: 'Active Commitments', value: '12'),
          _ReportRow(title: 'Fulfilled', value: '9'),
          _ReportRow(title: 'Pending', value: '3'),
          _ReportRow(title: 'Disputes', value: '1'),
        ];
      case 'Delivered Orders':
        return const [
          _ReportRow(title: 'Delivered Today', value: '24'),
          _ReportRow(title: 'Total Delivered', value: '712'),
          _ReportRow(title: 'On-time Rate', value: '94%'),
          _ReportRow(title: 'Average Delivery Time', value: '1h 22m'),
        ];
      case 'Canceled Orders':
        return const [
          _ReportRow(title: 'Canceled Today', value: '4'),
          _ReportRow(title: 'Total Canceled', value: '89'),
          _ReportRow(title: 'Cancel Rate', value: '7.9%'),
          _ReportRow(title: 'Most Canceled Product', value: 'Tomatoes'),
        ];
      case 'Accounts':
        return const [
          _ReportRow(title: 'Total Balance', value: '₦1,240,000'),
          _ReportRow(title: 'Pending Payouts', value: '₦52,300'),
          _ReportRow(title: 'Transactions Last 7 Days', value: '28'),
          _ReportRow(title: 'Collection Rate', value: '98%'),
        ];
      case 'Improvise':
        return const [
          _ReportRow(title: 'Suggested Improvements', value: '5'),
          _ReportRow(title: 'Field Notes', value: '3'),
          _ReportRow(title: 'Action Items', value: '4'),
          _ReportRow(title: 'Urgent Alerts', value: '1'),
        ];
      default:
        return const [
          _ReportRow(title: 'Summary Count', value: '0'),
        ];
    }
  }
}

class _ReportRow {
  final String title;
  final String value;

  const _ReportRow({required this.title, required this.value});
}
