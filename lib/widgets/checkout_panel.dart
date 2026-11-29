import 'package:flutter/material.dart';
import 'package:muarra_app_v1/core/constants/app_colors.dart';
import 'package:muarra_app_v1/models/discount.dart';
import 'package:muarra_app_v1/models/food_item.dart';
import 'package:muarra_app_v1/models/payment_type.dart';
import 'package:muarra_app_v1/models/staff.dart';

class CheckoutPanel extends StatefulWidget {
  final List<CartItem> items;
  final List<Discount> discounts;
  final Discount? appliedDiscount;
  final ValueChanged<Discount> onApplyDiscount;
  final VoidCallback onRemoveDiscount;
  final ValueChanged<CartItem> onIncrement;
  final ValueChanged<CartItem> onDecrement;
  final VoidCallback onClear;
  final VoidCallback onCheckout;
  final ValueChanged<String>? onCustomerNameChanged;
  final ValueChanged<PaymentType>? onPaymentTypeChanged;
  final List<Staff> staffs;
  final String? selectedCashierId;
  final bool isLoadingStaff;
  final ValueChanged<String?> onCashierChanged;

  const CheckoutPanel({
    super.key,
    required this.items,
    required this.discounts,
    required this.appliedDiscount,
    required this.onCustomerNameChanged,
    required this.onPaymentTypeChanged,
    required this.onApplyDiscount,
    required this.onRemoveDiscount,
    required this.onIncrement,
    required this.onDecrement,
    required this.onClear,
    required this.onCheckout,
    required this.staffs,
    required this.selectedCashierId,
    required this.isLoadingStaff,
    required this.onCashierChanged,
  });

  @override
  State<CheckoutPanel> createState() => _CheckoutPanelState();
}

class _CheckoutPanelState extends State<CheckoutPanel> {
  static const Color successColor = Color(0xFF16A34A);
  PaymentType _selectedPaymentType = PaymentType.cash;
  PaymentType get selectedPaymentType => _selectedPaymentType;

  final TextEditingController _customerNameController = TextEditingController();

  String? _error;

  int get subtotal => widget.items.fold(0, (sum, e) => sum + e.total);
  int get discountAmount => widget.appliedDiscount?.amountFor(subtotal) ?? 0;
  int get total => subtotal - discountAmount;

  String? get customerName {
    final name = _customerNameController.text.trim();
    return name.isEmpty ? null : name;
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;

    return Container(
      width: 340,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pesanan',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111318),
                    ),
                  ),
                ),
                if (items.isNotEmpty)
                  TextButton(
                    onPressed: widget.onClear,
                    child: const Text('Hapus semua'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Items
          Expanded(
            child: items.isEmpty
                ? const _EmptyCart()
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _CartRow(
                      item: items[i],
                      onIncrement: () => widget.onIncrement(items[i]),
                      onDecrement: () => widget.onDecrement(items[i]),
                    ),
                  ),
          ),

          // Summary
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              border: Border(
                top: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
              ),
            ),
            child: Column(
              children: [
                // DISCOUNT CODE (di atas subtotal)
                _buildDiscountSection(),
                const SizedBox(height: 16),

                _SummaryRow(label: 'Subtotal', value: formatRupiah(subtotal)),
                if (discountAmount > 0) ...[
                  const SizedBox(height: 8),
                  _SummaryRow(
                    label: 'Diskon (${widget.appliedDiscount!.code})',
                    value: '-${formatRupiah(discountAmount)}',
                    valueColor: successColor,
                  ),
                ],
                const SizedBox(height: 8),
                // _SummaryRow(label: 'Pajak (10%)', value: formatRupiah(tax)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                _SummaryRow(
                  label: 'Total',
                  value: formatRupiah(total),
                  bold: true,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed:
                        items.isEmpty ||
                            widget.selectedCashierId == null ||
                            widget.isLoadingStaff
                        ? null
                        : widget.onCheckout,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.primaryColor
                          .withValues(alpha: 0.3),
                      disabledForegroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Checkout',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountSection() {
    final applied = widget.appliedDiscount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // CUSTOMER NAME
        SizedBox(
          height: 44,
          child: TextField(
            onChanged: widget.onCustomerNameChanged,
            controller: _customerNameController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Nama customer (opsional)',
              hintStyle: const TextStyle(fontSize: 13),
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
              filled: true,
              fillColor: Colors.white,
              contentPadding: EdgeInsets.zero,
              border: _inputBorder(Colors.black.withValues(alpha: 0.1)),
              enabledBorder: _inputBorder(Colors.black.withValues(alpha: 0.1)),
              focusedBorder: _inputBorder(AppColors.primaryColor),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // CASHIER
        DropdownButtonFormField<String>(
          initialValue: widget.selectedCashierId,
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.badge_outlined, size: 18),
            hintText: widget.isLoadingStaff
                ? 'Memuat cashier...'
                : 'Pilih cashier',
            hintStyle: const TextStyle(fontSize: 13),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: _inputBorder(Colors.black.withValues(alpha: 0.1)),
            enabledBorder: _inputBorder(Colors.black.withValues(alpha: 0.1)),
            focusedBorder: _inputBorder(AppColors.primaryColor),
          ),
          items: widget.staffs.map((staff) {
            return DropdownMenuItem<String>(
              value: staff.id,
              child: Text(
                staff.name,
                style: const TextStyle(fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: widget.isLoadingStaff || widget.staffs.isEmpty
              ? null
              : widget.onCashierChanged,
        ),

        const SizedBox(height: 16),

        // PAYMENT TYPE
        const Text(
          'Payment Type',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF4B5563),
          ),
        ),
        const SizedBox(height: 8),

        DropdownButtonFormField<PaymentType>(
          initialValue: _selectedPaymentType,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.payment_rounded, size: 18),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: _inputBorder(Colors.black.withValues(alpha: 0.1)),
            enabledBorder: _inputBorder(Colors.black.withValues(alpha: 0.1)),
            focusedBorder: _inputBorder(AppColors.primaryColor),
          ),
          items: PaymentType.values.map((type) {
            return DropdownMenuItem(
              value: type,
              child: Text(type.label, style: const TextStyle(fontSize: 13)),
            );
          }).toList(),
          onChanged: (value) {
            if (value == null) return;

            setState(() => _selectedPaymentType = value);
            widget.onPaymentTypeChanged?.call(value);
          },
        ),

        const SizedBox(height: 16),

        // DISCOUNT
        const Text(
          'Kode Diskon',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF4B5563),
          ),
        ),
        const SizedBox(height: 8),

        DropdownButtonFormField<Discount>(
          initialValue: applied,
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.sell_outlined, size: 18),
            hintText: 'Pilih kode diskon',
            hintStyle: const TextStyle(fontSize: 13),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: _inputBorder(Colors.black.withValues(alpha: 0.1)),
            enabledBorder: _inputBorder(Colors.black.withValues(alpha: 0.1)),
            focusedBorder: _inputBorder(AppColors.primaryColor),
          ),
          items: widget.discounts.map((discount) {
            return DropdownMenuItem<Discount>(
              value: discount,
              child: Text(
                '${discount.code} - ${discount.label}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            );
          }).toList(),
          onChanged: (discount) {
            if (discount == null) {
              widget.onRemoveDiscount();
              return;
            }

            if (discount.isExpired) {
              setState(() => _error = 'Kode diskon sudah kedaluwarsa');
              return;
            }

            if (subtotal < discount.minSubtotal) {
              setState(() {
                _error =
                    'Minimal belanja ${formatRupiah(discount.minSubtotal)}';
              });
              return;
            }

            setState(() => _error = null);
            widget.onApplyDiscount(discount);
          },
        ),

        if (applied != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: successColor,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${applied.code} berhasil diterapkan',
                  style: const TextStyle(fontSize: 11, color: successColor),
                ),
              ),
              TextButton(
                onPressed: widget.onRemoveDiscount,
                child: const Text('Hapus'),
              ),
            ],
          ),
        ],

        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
            ),
          ),
      ],
    );
  }

  OutlineInputBorder _inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 48,
            color: Color(0xFFCBD0D8),
          ),
          SizedBox(height: 12),
          Text(
            'Belum ada pesanan',
            style: TextStyle(
              color: Color(0xFF858B98),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Pilih menu di sebelah kiri',
            style: TextStyle(color: Color(0xFFB0B5C0), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _CartRow extends StatelessWidget {
  final CartItem item;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  const _CartRow({
    required this.item,
    required this.onIncrement,
    required this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.primaryColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(item.food.icon, color: AppColors.primaryColor, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.food.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111318),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                formatRupiah(item.total),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.primaryColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        _QtyButton(icon: Icons.remove_rounded, onTap: onDecrement),
        SizedBox(
          width: 28,
          child: Text(
            '${item.qty}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ),
        _QtyButton(icon: Icons.add_rounded, onTap: onIncrement, filled: true),
      ],
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  const _QtyButton({
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: filled ? AppColors.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: filled
                ? AppColors.primaryColor
                : Colors.black.withValues(alpha: 0.12),
          ),
        ),
        child: Icon(
          icon,
          size: 16,
          color: filled ? Colors.white : const Color(0xFF111318),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: bold ? 16 : 13,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: bold ? const Color(0xFF111318) : const Color(0xFF858B98),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: base),
        Text(
          value,
          style: valueColor != null
              ? base.copyWith(color: valueColor, fontWeight: FontWeight.w700)
              : base,
        ),
      ],
    );
  }
}
