import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'package:multiselect_field/core/multi_select.dart';
import 'package:multiselect_field/core/chip_multiselect_field.dart';
import 'package:multiselect_field/core/search_multiselect_field.dart';
import 'package:multiselect_field/core/standard_multi_select_extension.dart';
import 'package:multiselect_field/core/standard_multi_select_menu_item.dart';

/// Standard implementation of [MultiSelectField].
///
/// Displays selected items as chips within the field area with full
/// multiselect functionality including search, grouping, and custom widgets.
class StandardMultiSelectField<T> extends MultiSelectField<T> {
  final Widget Function(bool isEmpty)? title;
  final Widget? footer;
  final Widget Function(Choice<T> choiceList)? singleSelectWidget;
  final Widget Function(Choice<T> choiceList)? multiSelectWidget;
  final bool cleanCurrentSelection;
  final List<Choice<T>> Function() data;
  final void Function(List<Choice<T>> choiceList, bool isFromDefaultData)?
  onSelect;
  final void Function(List<Choice<T>> selectedItems)? onChanged;
  final List<Choice<T>>? defaultData;
  final bool isMandatory;
  final bool singleSelection;
  final bool useTextFilter;
  final Decoration? decoration;
  final double? menuWidth;
  final double? menuHeight;
  final bool menuWidthBaseOnContent;
  final bool menuHeightBaseOnContent;
  final TextStyle? textStyleSingleSelection;
  final MenuStyle? menuStyle;
  final Widget Function(bool menuState, Choice<T>? choice)? iconLeft;
  final Widget Function(bool menuState, Choice<T>? choice)? iconRight;
  final ButtonStyle? buttonStyle;
  final bool mergeSelectedStyle;
  final ButtonStyle? selectedItemButtonStyle;
  final EdgeInsetsGeometry? itemPadding;
  final EdgeInsetsGeometry? selectedItemPadding;
  final Widget Function(Choice<T> choice)? itemMenuButton;
  final TextStyle? titleMenuStyle;
  final TextStyle? itemMenuStyle;

  /// Text style merged onto the label of the currently selected option row(s)
  /// (grouping titles are unaffected). Use it to give selection a weight or
  /// color change on top of [itemMenuStyle]. Defaults to `null` (no change).
  final TextStyle? selectedItemMenuStyle;

  final String? label;
  final bool staticLabel;
  final TextStyle? textStyleLabel;
  final Widget Function(String label)? labelBuilder;
  final bool selectAllOption;
  final bool showSelectedTick;
  final Widget? Function(Choice<T> choice, bool isSelected)? menuLeadingIcon;
  final Widget? Function(Choice<T> choice, bool isSelected)? menuTrailingIcon;
  final ItemColor? itemColor;

  /// When non-null, a hairline [Divider] of this color is drawn between
  /// adjacent option rows in the menu (grouping titles are never bordered).
  /// Defaults to `null` (no dividers), preserving the original layout.
  final Color? itemDividerColor;

  /// Overlay tint shown on menu rows while pressed/hovered/focused. Defaults
  /// to `null`, which keeps rows without an overlay (the original behavior).
  ///
  /// Applies to the built-in row style. If a custom [buttonStyle] is supplied
  /// (or a selected row uses [selectedItemButtonStyle] with
  /// [mergeSelectedStyle] `false`), that style takes over and the overlay is
  /// governed by it instead.
  final Color? pressedColor;

  final ScrollbarConfig? scrollbarConfig;
  final double iconSpacing;
  final FieldWidth? fieldWidth;
  final bool closeOnSelect;

  /// Background fill for grouping-title rows in the menu. When set, headers
  /// read as a distinct section band instead of a transparent label. Defaults
  /// to `null` (transparent header, original layout).
  final Color? groupHeaderBackgroundColor;

  /// Padding for grouping-title rows in the menu. Defaults to `null`, which
  /// applies a compact built-in padding shorter than the option rows so the
  /// header does not read as a tappable item.
  final EdgeInsetsGeometry? groupHeaderPadding;

  /// Colour of the trailing selected-check on option rows. Defaults to `null`,
  /// preserving the historical green tick. Only used when [showSelectedTick].
  final Color? selectedTickColor;

  /// Colour of the leading select-all checkbox on option rows. Defaults to
  /// `null`, preserving the historical green checkbox. Only used when
  /// [selectAllOption].
  final Color? selectAllIconColor;

  const StandardMultiSelectField({
    super.key,
    required this.data,
    this.onSelect,
    this.onChanged,
    this.title,
    this.defaultData,
    this.useTextFilter = false,
    this.decoration,
    this.singleSelection = false,
    this.menuHeightBaseOnContent = false,
    this.menuWidthBaseOnContent = false,
    this.itemMenuButton,
    this.buttonStyle,
    this.mergeSelectedStyle = false,
    this.selectedItemButtonStyle,
    this.itemPadding,
    this.selectedItemPadding,
    this.iconLeft,
    this.iconRight,
    this.menuStyle,
    this.menuHeight,
    this.menuWidth,
    this.footer,
    this.multiSelectWidget,
    this.singleSelectWidget,
    this.isMandatory = false,
    this.itemMenuStyle,
    this.selectedItemMenuStyle,
    this.titleMenuStyle,
    this.textStyleSingleSelection,
    this.cleanCurrentSelection = false,
    this.selectAllOption = false,
    this.showSelectedTick = true,
    this.menuLeadingIcon,
    this.menuTrailingIcon,
    this.itemColor,
    this.itemDividerColor,
    this.pressedColor,
    this.label,
    this.staticLabel = false,
    this.textStyleLabel,
    this.labelBuilder,
    this.scrollbarConfig,
    this.iconSpacing = 0,
    this.fieldWidth,
    this.closeOnSelect = false,
    this.groupHeaderBackgroundColor,
    this.groupHeaderPadding,
    this.selectedTickColor,
    this.selectAllIconColor,
  }) : super.internal();

  @override
  State<StandardMultiSelectField<T>> createState() =>
      _StandardMultiSelectFieldState<T>();
}

class _StandardMultiSelectFieldState<T>
    extends State<StandardMultiSelectField<T>>
    with AutomaticKeepAliveClientMixin {
  final bool _isMobile =
      (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android);
  final GlobalKey _selectedItemKey = GlobalKey();

  List<Choice<T>> _selectedChoice = [];
  List<Choice<T>> _onFilteredChoice = [];

  bool _isTap = false;

  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final FocusNode _focusNodeTextField = FocusNode();
  final MenuController _menuController = MenuController();

  bool _onSelected = false;
  bool _selectAllActive = false;
  bool _wasKeyboardOpen = false;

  List<Choice<T>> get _cleanData => widget
      .data()
      .where((ele) => ele.key != null && ele.key!.isNotEmpty)
      .toList();

  @override
  void initState() {
    super.initState();

    if (widget.defaultData != null && widget.defaultData!.isNotEmpty) {
      _selectedChoice.clear();
      _selectedChoice.addAll(widget.defaultData!);
    }
  }

  @override
  void didUpdateWidget(covariant StandardMultiSelectField<T> oldWidget) {
    if (widget.defaultData != null &&
        widget.defaultData!.isNotEmpty &&
        widget.singleSelection) {
      if (!listEquals(_selectedChoice, widget.defaultData!) &&
          oldWidget.defaultData != widget.defaultData) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          log('didUpdateWidget from multiselect lib was called');
          _selectedChoice = widget.defaultData!;
          widget.onSelect?.call(_selectedChoice, true);
        });
      }
    }

    if (_selectedChoice.isNotEmpty && widget.cleanCurrentSelection) {
      _selectedChoice.clear();
    }

    bool equalData = isSameData(_selectedChoice, widget.data());

    if (equalData) {
      _selectAllActive = true;
    } else if (_selectAllActive && widget.selectAllOption && !equalData) {
      _selectAllActive = false;
    }

    super.didUpdateWidget(oldWidget);
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _focusNode.dispose();
    _textController.dispose();
    _focusNodeTextField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    double currentMenuHeight = widget.menuHeight ?? 300;

    WidgetsBinding.instance.addPostFrameCallback((obs) {
      if (!mounted) return;

      final isKeyboardOpen = View.of(context).viewInsets.bottom > 0;
      final keyboardChanged = isKeyboardOpen != _wasKeyboardOpen;
      _wasKeyboardOpen = isKeyboardOpen;

      if (!keyboardChanged || !_menuController.isOpen) return;

      if (isKeyboardOpen) {
        _menuController.open(position: const Offset(0, double.infinity));
      } else {
        _menuController.close();
        _menuController.open();
      }
    });

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.title != null) widget.title!(_selectedChoice.isEmpty),
          LayoutBuilder(
            builder: (context, size) {
              final options = _onFilteredChoice
                  .where((element) => element.value.isNotEmpty)
                  .toList();

              final effectiveScrollbarConfig =
                  widget.scrollbarConfig ??
                  ScrollbarConfig(
                    visible: true,
                    themeData: ScrollbarThemeData(
                      thickness: WidgetStateProperty.all(6.0),
                      thumbColor: WidgetStateProperty.all(
                        Colors.blue.withValues(alpha: 0.7),
                      ),
                      trackColor: WidgetStateProperty.all(
                        Colors.grey.withValues(alpha: 0.3),
                      ),
                      radius: const Radius.circular(4.0),
                    ),
                  );

              final scrollbarThemeData = effectiveScrollbarConfig.visible
                  ? effectiveScrollbarConfig.themeData ?? ScrollbarThemeData()
                  : ScrollbarThemeData(
                      thickness: WidgetStateProperty.all(0.0),
                      thumbVisibility: WidgetStateProperty.all(false),
                      trackVisibility: WidgetStateProperty.all(false),
                    );

              return ScrollbarTheme(
                data: scrollbarThemeData,
                child: MenuAnchor(
                  alignmentOffset: const Offset(0, 5),
                  controller: _menuController,
                  builder: (context, menu, child) {
                    currentMenuHeight = widget.menuHeightBaseOnContent
                        ? size.maxHeight
                        : widget.menuHeight ?? double.infinity;

                    return InkWell(
                      hoverColor: Colors.transparent,
                      overlayColor: const WidgetStatePropertyAll<Color>(
                        Colors.transparent,
                      ),
                      onTap: () {
                        if (menu.isOpen) {
                          menu.close();
                        } else {
                          menu.open();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _selectedItemKey.ensureVisibleCentered();
                          });
                        }

                        if (!_focusNodeTextField.hasFocus) {
                          _focusNodeTextField.requestFocus();
                        }
                        _arrowEnableOrNot();
                      },
                      onTapDown: (down) {
                        _textController.clear();
                        _arrowEnableOrNot();
                        _onFilteredChoice = widget.data();
                      },
                      child: KeyboardListener(
                        focusNode: _focusNode,
                        onKeyEvent: (event) {
                          if (event.runtimeType == KeyDownEvent) {
                            if (event.logicalKey ==
                                LogicalKeyboardKey.backspace) {
                              if (_selectedChoice.isNotEmpty &&
                                  _textController.text.isEmpty) {
                                _addOrRemove(
                                  _selectedChoice[_selectedChoice.length - 1],
                                );
                              }
                            }

                            if (event.logicalKey == LogicalKeyboardKey.enter) {
                              if (_textController.text.isNotEmpty) {
                                final matches = widget.data().where(
                                  (filter) =>
                                      filter.value.toLowerCase() ==
                                      _textController.text.toLowerCase(),
                                );
                                if (matches.isNotEmpty) {
                                  _addOrRemove(matches.first);
                                }
                              }
                            }
                          }
                        },
                        child: Container(
                          width: widget.fieldWidth == null
                              ? size.maxWidth
                              : widget.fieldWidth!.value,
                          constraints: const BoxConstraints(minHeight: 45),
                          decoration: widget.decoration,
                          padding: const EdgeInsets.all(5),
                          margin: const EdgeInsets.only(top: 2),
                          child: Flex(
                            direction: Axis.horizontal,
                            mainAxisSize:
                                widget.fieldWidth == FieldWidth.fitContent
                                ? MainAxisSize.min
                                : MainAxisSize.max,
                            mainAxisAlignment:
                                widget.fieldWidth == FieldWidth.fitContent
                                ? MainAxisAlignment.start
                                : MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (widget.iconLeft != null)
                                widget.iconLeft!(
                                  _menuController.isOpen,
                                  _selectedChoice.isNotEmpty
                                      ? _selectedChoice.first
                                      : null,
                                ),
                              Flexible(
                                fit: FlexFit.loose,
                                child: Wrap(
                                  direction: Axis.horizontal,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  alignment: WrapAlignment.start,
                                  runAlignment: WrapAlignment.center,
                                  spacing: 7,
                                  runSpacing: _isMobile ? 0 : 7,
                                  children: [
                                    if ((_selectedChoice.isEmpty ||
                                            widget.staticLabel) &&
                                        !widget.useTextFilter &&
                                        widget.label != null)
                                      widget.labelBuilder != null
                                          ? widget.labelBuilder!(widget.label!)
                                          : Text(
                                              widget.label!,
                                              style: widget.textStyleLabel,
                                            ),
                                    if (_selectedChoice.isNotEmpty)
                                      ..._selectedChoice.map((element) {
                                        if (!widget.singleSelection) {
                                          return widget.multiSelectWidget !=
                                                  null
                                              ? widget.multiSelectWidget!(
                                                  element,
                                                )
                                              : ChipMultiselectField(
                                                  title: element.value,
                                                  onDeleted: () =>
                                                      _addOrRemove(element),
                                                );
                                        } else if (!widget.staticLabel) {
                                          return widget.singleSelectWidget !=
                                                  null
                                              ? widget.singleSelectWidget!(
                                                  element,
                                                )
                                              : Text(
                                                  element.value,
                                                  style:
                                                      widget
                                                          .textStyleSingleSelection ??
                                                      Theme.of(context)
                                                          .textTheme
                                                          .labelLarge,
                                                );
                                        } else {
                                          return SizedBox.shrink();
                                        }
                                      }),
                                    if (widget.useTextFilter &&
                                        _menuController.isOpen)
                                      SearchMultiselectField(
                                        focusNodeTextField: _focusNodeTextField,
                                        isMobile: _isMobile,
                                        label: widget.label,
                                        textStyleLabel: widget.textStyleLabel,
                                        onTap: () {
                                          if (!menu.isOpen) menu.open();
                                        },
                                        onChange: (value) {
                                          _textController.text = value;
                                          if (!menu.isOpen) menu.open();
                                          _onSelected = false;
                                          setState(() {
                                            _onFilteredChoice = _onSelected
                                                ? widget.data()
                                                : widget.data().filterByValue(
                                                    _textController.text,
                                                  );
                                          });
                                        },
                                      ),
                                  ],
                                ),
                              ),
                              widget.iconRight == null
                                  ? Padding(
                                      padding: EdgeInsets.only(
                                        left: widget.iconSpacing,
                                      ),
                                      child: Icon(
                                        menu.isOpen
                                            ? Icons.arrow_drop_up
                                            : Icons.arrow_drop_down,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .secondary,
                                      ),
                                    )
                                  : widget.iconRight!(
                                      _menuController.isOpen,
                                      _selectedChoice.isNotEmpty
                                          ? _selectedChoice.first
                                          : null,
                                    ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  menuChildren: [
                    if (widget.selectAllOption && widget.data().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: CheckboxMenuButton(
                          value: _selectAllActive,
                          onChanged: (vale) {
                            _selectAllActive = !_selectAllActive;
                            _selectedChoice = _selectAllActive
                                ? _cleanData
                                : [];
                            widget.onSelect?.call(_selectedChoice, false);
                            widget.onChanged?.call(_selectedChoice);
                          },
                          child: Text("All"),
                        ),
                      ),
                    for (final (index, choice) in options.indexed)
                      StandardMultiSelectMenuItem<T>(
                        result: choice,
                        isGroupingTitle: choice.isGroupingTitle,
                        isSelected: choice.isSelectedIn(_selectedChoice),
                        showTopDivider:
                            widget.itemDividerColor != null &&
                            options.hasDividerBefore(index),
                        dividerColor: widget.itemDividerColor,
                        maxWidth: size.maxWidth,
                        menuWidthBaseOnContent: widget.menuWidthBaseOnContent,
                        itemPadding: widget.itemPadding,
                        selectedItemPadding: widget.selectedItemPadding,
                        closeOnActivate:
                            widget.closeOnSelect ||
                            widget.singleSelection ||
                            widget.data().length == 1,
                        itemKey: choice.isFirstSelectedIn(_selectedChoice)
                            ? _selectedItemKey
                            : null,
                        showSelectedTick: widget.showSelectedTick,
                        selectAllOption: widget.selectAllOption,
                        buttonStyle: widget.buttonStyle,
                        selectedItemButtonStyle: widget.selectedItemButtonStyle,
                        mergeSelectedStyle: widget.mergeSelectedStyle,
                        itemColor: widget.itemColor,
                        pressedColor: widget.pressedColor,
                        isMobile: _isMobile,
                        titleMenuStyle: widget.titleMenuStyle,
                        itemMenuStyle: widget.itemMenuStyle,
                        selectedItemMenuStyle: widget.selectedItemMenuStyle,
                        groupHeaderBackgroundColor:
                            widget.groupHeaderBackgroundColor,
                        groupHeaderPadding: widget.groupHeaderPadding,
                        selectedTickColor: widget.selectedTickColor,
                        selectAllIconColor: widget.selectAllIconColor,
                        itemMenuButton: widget.itemMenuButton,
                        leadingIconBuilder: widget.menuLeadingIcon,
                        trailingIconBuilder: widget.menuTrailingIcon,
                        onTap: () {
                          _addOrRemove(choice);
                          if (!widget.singleSelection && widget.useTextFilter) {
                            _textController.clear();
                          }
                        },
                      ),
                  ],
                  style:
                      widget.menuStyle ??
                      MenuStyle(
                        elevation: const WidgetStatePropertyAll<double>(5),
                        visualDensity: VisualDensity.adaptivePlatformDensity,
                        maximumSize:
                            widget.menuWidthBaseOnContent &&
                                widget.menuHeightBaseOnContent
                            ? null
                            : WidgetStatePropertyAll<Size>(
                                Size(
                                  widget.menuWidth ?? size.maxWidth,
                                  currentMenuHeight,
                                ),
                              ),
                      ),
                ),
              );
            },
          ),
          if (widget.footer != null) widget.footer!,
        ],
      ),
    );
  }

  void _arrowEnableOrNot() => setState(() => _isTap = !_isTap);

  void _addOrRemove(Choice<T>? va) {
    if (va != null) {
      if (widget.singleSelection) {
        if (_selectedChoice.isNotEmpty &&
            va.isSelectedIn(_selectedChoice) &&
            !widget.isMandatory) {
          _selectedChoice.clear();
          _textController.clear();
        } else {
          _selectedChoice = [va];
          _textController.text = va.value;
          _onSelected = true;

          if (widget.useTextFilter && !_focusNodeTextField.hasFocus) {
            _focusNodeTextField.requestFocus();
          }
        }
        _onSelected = _selectedChoice.isNotEmpty;
      } else {
        if (va.isSelectedIn(_selectedChoice)) {
          if (widget.isMandatory) {
            if (_selectedChoice.isNotEmpty) {
              _selectedChoice.remove(va);
            }
          } else {
            _selectedChoice.remove(va);
          }
        } else {
          _selectedChoice.add(va);

          if (widget.useTextFilter && !_focusNodeTextField.hasFocus) {
            _focusNodeTextField.requestFocus();
          }
        }
      }

      widget.onSelect?.call(_selectedChoice, false);
      widget.onChanged?.call(_selectedChoice);
      _onFilteredChoice = _cleanData;
      setState(() {});
    }
  }
}
