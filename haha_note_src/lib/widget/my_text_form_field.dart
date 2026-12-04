import 'package:flutter/material.dart';

// 特点是错误文案可复制可软换行（默认的 TextFormField 超过屏幕宽度会截断）
class MyTextFormField extends StatelessWidget {
  final TextEditingController controller;
  final bool obscureText;
  final InputDecoration? decoration;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final bool readOnly;

  const MyTextFormField({
    super.key,
    required this.controller,
    this.obscureText = false,
    this.decoration = const InputDecoration(),
    this.validator,
    this.onFieldSubmitted,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      readOnly: readOnly,
      controller: controller,
      obscureText: obscureText,
      decoration: decoration,
      validator: validator,
      errorBuilder: (bctx, value) {
        return Container(
          color: Colors.red,
          padding: const EdgeInsets.all(2),
          child: SelectableText(value, style: const TextStyle(color: Colors.white))
        );
      },
      onFieldSubmitted: onFieldSubmitted,
    );
  }
}
