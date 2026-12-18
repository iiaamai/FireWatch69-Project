import 'package:flutter/material.dart';

import '../fw_screen.dart';
import '../constants.dart';
import '../utils/form_field_errors.dart';
import 'location_picker.dart';

typedef ResidentEditProfileSheetResult = ({
  String fullName,
  String phone,
  String address,
});

/// Reference-style edit profile bottom sheet (handle, title, close, dark save).
class ProfileFormSheet {
  ProfileFormSheet._();

  static Future<ResidentEditProfileSheetResult?> showEditProfile(
    BuildContext context, {
    required String fullName,
    required String email,
    required String phone,
    required String address,
  }) async {
    final name = TextEditingController(text: fullName);
    final phoneCtrl = TextEditingController(text: phone);
    final emailCtrl = TextEditingController(text: email);
    final addressCtrl = TextEditingController(text: address);

    try {
      return await showModalBottomSheet<ResidentEditProfileSheetResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          String? nameError;
          String? phoneError;
          String? addressError;
          return StatefulBuilder(
            builder: (ctx, setModal) {
              return _SheetScaffold(
                title: 'Edit profile',
                onClose: () => Navigator.pop(ctx),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _LabeledField(
                        label: 'Full name',
                        controller: name,
                        errorText: nameError,
                      ),
                      SizedBox(height: 16.h),
                      _LabeledField(
                        label: 'Email',
                        controller: emailCtrl,
                        readOnly: true,
                        prefixIcon: Icons.mail_outline,
                      ),
                      SizedBox(height: 16.h),
                      _LabeledField(
                        label: 'Mobile number',
                        controller: phoneCtrl,
                        prefixIcon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        errorText: phoneError,
                      ),
                      SizedBox(height: 16.h),
                      _LabeledField(
                        label: 'Address',
                        controller: addressCtrl,
                        prefixIcon: Icons.place_outlined,
                        maxLines: 2,
                        errorText: addressError,
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await FireWatchLocationPicker.open(
                            ctx,
                            address: addressCtrl.text,
                          );
                          if (picked != null && ctx.mounted)
                            setModal(() => addressCtrl.text = picked.address);
                        },
                        icon: const Icon(Icons.edit_location_alt_outlined),
                        label: const Text('Pick address on map'),
                      ),
                      SizedBox(height: 14.h),
                      SizedBox(height: 12.h),
                      Text(
                        'Your email and verified resident status are managed by Barangay 69. Contact the barangay office to change your login email.',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Fw69Colors.neutralTextMuted,
                          height: 1.4,
                        ),
                      ),
                      SizedBox(height: 20.h),
                      _PrimarySheetButton(
                        label: 'Save changes',
                        onPressed: () {
                          final n = requiredText(
                            name.text,
                            'Enter your full name.',
                          );
                          final p = optionalPhoneError(phoneCtrl.text);
                          final a = requiredText(
                            addressCtrl.text,
                            'Enter your home address.',
                          );
                          setModal(() {
                            nameError = n;
                            phoneError = p;
                            addressError = a;
                          });
                          if (n != null || p != null || a != null) return;
                          Navigator.pop(ctx, (
                            fullName: name.text.trim(),
                            phone: phoneCtrl.text.trim(),
                            address: addressCtrl.text.trim(),
                          ));
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      name.dispose();
      phoneCtrl.dispose();
      emailCtrl.dispose();
      addressCtrl.dispose();
    }
  }
}

class _SheetScaffold extends StatelessWidget {
  const _SheetScaffold({
    required this.title,
    required this.onClose,
    required this.child,
  });

  final String title;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: Fw69Colors.neutralSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 24.h),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Fw69Colors.neutralBorder,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                        color: Fw69Colors.neutralText,
                      ),
                    ),
                  ),
                  Material(
                    color: Fw69Colors.neutralBg,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onClose,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 36.w,
                        height: 36.w,
                        child: Icon(
                          Icons.close,
                          size: 20.sp,
                          color: Fw69Colors.neutralTextMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.controller,
    this.readOnly = false,
    this.prefixIcon,
    this.keyboardType,
    this.maxLines = 1,
    this.errorText,
  });

  final String label;
  final TextEditingController controller;
  final bool readOnly;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
            color: Fw69Colors.neutralText,
          ),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: TextStyle(fontSize: 15.sp, color: Fw69Colors.neutralText),
          decoration: InputDecoration(
            filled: true,
            fillColor: readOnly
                ? Fw69Colors.neutralBg
                : Fw69Colors.neutralSurface,
            errorText: errorText,
            prefixIcon: prefixIcon != null
                ? Icon(
                    prefixIcon,
                    size: 20.sp,
                    color: Fw69Colors.neutralTextMuted,
                  )
                : null,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 14.w,
              vertical: 14.h,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: const BorderSide(color: Fw69Colors.neutralBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: const BorderSide(color: Fw69Colors.neutralBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: const BorderSide(
                color: Fw69Colors.neutralActive,
                width: 1.5,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: const BorderSide(color: Fw69Colors.neutralBorder),
            ),
          ),
        ),
      ],
    );
  }
}

class _PrimarySheetButton extends StatelessWidget {
  const _PrimarySheetButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Fw69Colors.neutralActive,
        foregroundColor: Fw69Colors.neutralOnDark,
        minimumSize: Size.fromHeight(52.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.sp),
      ),
    );
  }
}
