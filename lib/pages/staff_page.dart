import 'package:flutter/material.dart';
import 'package:muarra_app_v1/core/constants/app_colors.dart';
import 'package:muarra_app_v1/features/staff/services/staff_service.dart';
import 'package:muarra_app_v1/models/staff.dart';
import 'package:muarra_app_v1/pages/take_photo_page.dart';

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  static const double minTableWidth = 900;

  final StaffService _staffService = StaffService();

  String query = '';

  List<Staff> staffs = [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchStaff();
  }

  Future<void> _fetchStaff() async {
    try {
      final result = await _staffService.getStaff();

      if (!mounted) return;

      setState(() {
        staffs = result;
        isLoading = false;
        errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  List<Staff> get filtered {
    final q = query.toLowerCase();

    return staffs.where((s) {
      return s.name.toLowerCase().contains(q) ||
          s.email.toLowerCase().contains(q) ||
          s.phoneNumber.toLowerCase().contains(q) ||
          (s.branchName ?? '').toLowerCase().contains(q);
    }).toList();
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';

    final localDate = date.toLocal();

    final d = localDate.day.toString().padLeft(2, '0');
    final m = localDate.month.toString().padLeft(2, '0');
    final y = localDate.year;
    final h = localDate.hour.toString().padLeft(2, '0');
    final min = localDate.minute.toString().padLeft(2, '0');

    return '$d/$m/$y $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    final data = filtered;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(errorMessage!),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              isLoading = true;
                              errorMessage = null;
                            });
                            _fetchStaff();
                          },
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  )
                : _buildTable(data),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Staff',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111318),
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Daftar staff yang terdaftar',
                style: TextStyle(fontSize: 13, color: Color(0xFF858B98)),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 260,
          child: TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: InputDecoration(
              hintText: 'Cari nama, email, atau cabang...',
              hintStyle: const TextStyle(fontSize: 12),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              filled: true,
              fillColor: Colors.white,
              contentPadding: EdgeInsets.zero,
              border: _inputBorder(Colors.black.withValues(alpha: 0.08)),
              enabledBorder: _inputBorder(Colors.black.withValues(alpha: 0.08)),
              focusedBorder: _inputBorder(AppColors.primaryColor),
            ),
          ),
        ),
      ],
    );
  }

  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
  }

  Widget _buildTable(List<Staff> data) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = constraints.maxWidth < minTableWidth
              ? minTableWidth
              : constraints.maxWidth;

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      children: [
                        const _HeaderRow(),
                        const Divider(height: 1),
                        Expanded(
                          child: data.isEmpty
                              ? const _EmptyState()
                              : ListView.separated(
                                  itemCount: data.length,
                                  separatorBuilder: (_, _) => Divider(
                                    height: 1,
                                    color: Colors.black.withValues(alpha: 0.05),
                                  ),
                                  itemBuilder: (context, i) {
                                    return _buildRow(data[i]);
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  border: Border(
                    top: BorderSide(
                      color: Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                child: Text(
                  'Menampilkan ${data.length} dari ${staffs.length} staff',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF858B98),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRow(Staff s) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          // Nama
          Expanded(
            flex: 3,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: AppColors.primaryColor.withValues(
                    alpha: 0.1,
                  ),
                  child: Text(
                    s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111318),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Email
          Expanded(
            flex: 3,
            child: Text(
              s.email,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
            ),
          ),

          // Nomor telepon
          Expanded(
            flex: 2,
            child: Text(
              s.phoneNumber.isEmpty ? '-' : s.phoneNumber,
              style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
            ),
          ),

          // Status
          Expanded(
            flex: 2,
            child: Text(
              s.absensi?.createdAt != null ? 'Sudah Absen' : 'Belum Absen',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: s.absensi?.createdAt != null
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFDC2626),
              ),
            ),
          ),

          // Jam Absensi
          Expanded(
            flex: 2,
            child: Text(
              _formatDate(s.absensi?.createdAt),
              style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
            ),
          ),

          // Action
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final result = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          TakePhotoPage(staffs: staffs, initialStaffId: s.id),
                    ),
                  );

                  if (result == true && mounted) {
                    setState(() {
                      isLoading = true;
                    });

                    await _fetchStaff();
                  }
                },
                icon: const Icon(Icons.camera_alt_outlined, size: 15),
                label: const Text('Take Photo', style: TextStyle(fontSize: 11)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
      color: Color(0xFF858B98),
    );

    return Container(
      color: const Color(0xFFF9FAFB),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: const Row(
        children: [
          Expanded(flex: 3, child: Text('NAMA STAFF', style: style)),
          Expanded(flex: 3, child: Text('EMAIL', style: style)),
          Expanded(flex: 2, child: Text('TELEPON', style: style)),
          Expanded(flex: 2, child: Text('STATUS', style: style)),
          Expanded(flex: 2, child: Text('JAM ABSENSI', style: style)),
          Expanded(flex: 2, child: Text('ACTION', style: style)),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.people_outline_rounded,
            size: 44,
            color: Color(0xFFCBD0D8),
          ),
          SizedBox(height: 12),
          Text(
            'Staff tidak ditemukan',
            style: TextStyle(
              color: Color(0xFF858B98),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
