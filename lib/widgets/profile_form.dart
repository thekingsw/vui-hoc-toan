import 'package:flutter/material.dart';

import '../services/profile_logic.dart';
import '../theme/game_theme.dart';

/// Form hồ sơ bé (Đợt 4): nhập tên, chọn lớp, chọn giới tính.
/// Widget thuần (nhận tham số + callback) để test tràn được;
/// dùng chung cho màn tạo hồ sơ lần đầu và sửa hồ sơ ở Góc phụ huynh.
class ProfileForm extends StatefulWidget {
  const ProfileForm({
    super.key,
    this.initialName = '',
    this.initialGrade = defaultProfileGrade,
    this.initialGender = defaultProfileGender,
    this.submitLabel = 'Bắt đầu nào!',
    required this.onSubmit,
  });

  final String initialName;
  final int initialGrade;
  final String initialGender;
  final String submitLabel;

  /// Gọi khi bấm nút xác nhận với (tên đã cắt khoảng trắng, lớp, giới tính).
  final void Function(String name, int grade, String gender) onSubmit;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late final TextEditingController _nameController;
  late int _grade;
  late String _gender;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _grade = normalizeGrade(widget.initialGrade);
    _gender = normalizeGender(widget.initialGender);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final error = validateProfileName(_nameController.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    widget.onSubmit(
      sanitizeProfileName(_nameController.text),
      _grade,
      _gender,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tên của bé',
            style: TextStyle(
              fontFamily: 'Baloo2',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: GameColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            maxLength: 24,
            style: const TextStyle(fontSize: 19),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Ví dụ: Bé',
              counterText: '',
              prefixIcon: Icon(Icons.face),
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 18),
          const Text(
            'Bé học lớp mấy?',
            style: TextStyle(
              fontFamily: 'Baloo2',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: GameColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final grade in profileGrades)
                _choiceChip(
                  label: 'Lớp $grade',
                  selected: _grade == grade,
                  onTap: () => setState(() => _grade = grade),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Bé là bé trai hay bé gái?',
            style: TextStyle(
              fontFamily: 'Baloo2',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: GameColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _choiceChip(
                label: 'Bé trai',
                selected: _gender == genderBoy,
                onTap: () => setState(() => _gender = genderBoy),
              ),
              _choiceChip(
                label: 'Bé gái',
                selected: _gender == genderGirl,
                onTap: () => setState(() => _gender = genderGirl),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 56,
            child: ElevatedButton(
              onPressed: _submit,
              child: Text(widget.submitLabel,
                  style: const TextStyle(fontSize: 19)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _choiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? GameColors.accent : Colors.white,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56, minWidth: 104),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: selected ? GameColors.accent : GameColors.mystery,
              width: 2,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : GameColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
