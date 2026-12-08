import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

class MultiTagAutoComplete extends StatefulWidget {
  final List<TagsData> allTags;
  final List<TagsData> initialTags;
  final Function(List<TagsData>) onTagsChanged;
  final Function(String) onAddNewTag;

  const MultiTagAutoComplete({
    Key? key,
    required this.allTags,
    this.initialTags = const [],
    required this.onTagsChanged,
    required this.onAddNewTag,
  }) : super(key: key);

  @override
  _MultiTagAutoCompleteState createState() => _MultiTagAutoCompleteState();
}

class _MultiTagAutoCompleteState extends State<MultiTagAutoComplete> {
  List<TagsData> _selectedTags = [];
  TextEditingController? _fieldController;

  @override
  void initState() {
    super.initState();
    _selectedTags = List<TagsData>.from(widget.initialTags);
  }

  bool _isSelected(TagsData tag) => _selectedTags
      .any((t) => t.name?.toLowerCase() == tag.name?.toLowerCase());

  void _addTag(TagsData tag) {
    if (_isSelected(tag)) return;
    _selectedTags.add(tag);
    widget.onTagsChanged(_selectedTags);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: .min,
      mainAxisAlignment: .start,
      crossAxisAlignment: .start,
      children: [
        Autocomplete<TagsData>(
          displayStringForOption: (option) => "",
          optionsBuilder: (TextEditingValue textEditingValue) {
            final query = textEditingValue.text.trim();
            if (query.isEmpty) {
              return const Iterable<TagsData>.empty();
            }
            var matchingTags = widget.allTags.where((TagsData option) {
              return (option.name ?? "")
                  .toLowerCase()
                  .contains(query.toLowerCase());
            }).toList();

            // If no match, add option to create a new tag
            if (matchingTags.isEmpty) {
              return [TagsData(name: "+ Add '$query'")];
            }
            return matchingTags;
          },
          onSelected: (TagsData selection) {
            if (selection.name!.startsWith("+ Add '")) {
              // Create + add a brand-new tag
              String newTagName = selection.name!
                  .replaceFirst("+ Add '", '')
                  .replaceFirst(RegExp(r"'$"), '')
                  .trim();
              if (newTagName.isNotEmpty && !_isSelected(TagsData(name: newTagName))) {
                widget.onAddNewTag(newTagName);
                _addTag(TagsData(name: newTagName));
              }
            } else {
              // Add selected existing tag to the list
              _addTag(selection);
            }
            _fieldController?.clear();
          },
          fieldViewBuilder: (BuildContext context,
              TextEditingController fieldTextEditingController,
              FocusNode fieldFocusNode,
              VoidCallback _) {
            _fieldController = fieldTextEditingController;
            return TextField(
              style: TextStyle(
                color: ColorsRes.mainTextColor,
                fontSize: 15,
              ),
              controller: fieldTextEditingController,
              focusNode: fieldFocusNode,
              decoration: InputDecoration(
                fillColor: Theme.of(context).cardColor,
                hintStyle: TextStyle(
                  color: ColorsRes.subTitleTextColor,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: ColorsRes.subTitleTextColor,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: ColorsRes.subTitleTextColor,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: ColorsRes.mainTextColor,
                  ),
                ),
                hintText: getTranslatedValue(context, tagsHintLabel),
                isDense: true,
                filled: true,
              ),
            );
          },
          optionsViewBuilder: (BuildContext context,
              AutocompleteOnSelected<TagsData> onSelected,
              Iterable<TagsData> options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                child: Container(
                  color: Theme.of(context).cardColor,
                  width: context.width - 30,
                  constraints: BoxConstraints(maxHeight: 200),
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: options.length,
                    itemBuilder: (BuildContext context, int index) {
                      final TagsData option = options.elementAt(index);
                      return _isSelected(option)
                          ? SizedBox.shrink()
                          : InkWell(
                              onTap: () {
                                onSelected(option);
                              },
                              child: Padding(
                                padding: EdgeInsetsDirectional.all(12),
                                child: CustomTextLabel(
                                  text: option.name!,
                                  style: TextStyle(
                                    color: ColorsRes.mainTextColor,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        if (_selectedTags.isNotEmpty) getSizedBox(height: 5),
        if (_selectedTags.isNotEmpty)
          Container(
            width: context.width,
            height: 35,
            child: ListView(
              shrinkWrap: true,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              children: _selectedTags.map(
                (tag) {
                  return Padding(
                    padding: EdgeInsetsDirectional.only(start: 5),
                    child: Chip(
                      padding: EdgeInsetsDirectional.zero,
                      visualDensity: VisualDensity.compact,
                      label: CustomTextLabel(
                        text: tag.name!,
                        style: TextStyle(
                          color: ColorsRes.mainTextColor,
                        ),
                      ),
                      deleteIcon: Icon(
                        Icons.cancel_outlined,
                        color: ColorsRes.appColorRed,
                        size: 15,
                      ),
                      labelStyle: TextStyle(
                        color: ColorsRes.mainTextColor,
                      ),
                      side: BorderSide.none,
                      color:
                          WidgetStatePropertyAll(Theme.of(context).cardColor),
                      onDeleted: () {
                        _selectedTags.remove(tag);
                        widget.onTagsChanged(_selectedTags);
                        setState(() {});
                      },
                    ),
                  );
                },
              ).toList(),
            ),
          ),
      ],
    );
  }
}
