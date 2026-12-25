import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

import '../../tool/generate_app_icons.dart';

void main() {
  final source = File('assets_source/images/icon/app.svg').readAsStringSync();

  test('the dark plate draws the plate layer of app.svg as it stands', () {
    const cool = 'fill="url(#cool)"';
    final edited = source.replaceFirst(cool, '$cool opacity="0.5"');
    expect(edited, isNot(source));

    final svg = darkPlateDocument(edited, 1024);

    expect(svg, endsWith('</defs><use xlink:href="#plate-fill"/></svg>'));
    final dark = _ids(svg);
    expect(
      [
        for (final rect in dark['plate-fill']!.childElements)
          (rect.getAttribute('fill'), rect.getAttribute('opacity')),
      ],
      [('url(#basecolor)', null), ('url(#cool)', '0.5'), ('url(#warm)', null)],
    );
    List<(String?, String?)> stops(String id) => [
      for (final stop in dark[id]!.findElements('stop'))
        (stop.getAttribute('stop-color'), stop.getAttribute('stop-opacity')),
    ];
    expect(stops('basecolor'), [
      ('#242c3a', '1'),
      ('#1a212e', '1'),
      ('#131823', '1'),
    ]);
    expect(stops('cool'), [
      ('#3b689c', '0.18'),
      ('#3b689c', '0.11'),
      ('#3b689c', '0'),
    ]);
    expect(stops('warm'), [
      ('#2c7da0', '0.22'),
      ('#2c7da0', '0.14'),
      ('#2c7da0', '0'),
    ]);
  });

  test('the dark art changes only the shadow and lights of app.svg', () {
    final light = iconProducts(source)
        .whereType<ImageProduct>()
        .singleWhere((product) => product.path.endsWith('/Assets/art.png'))
        .svg;

    final svg = darkArtDocument(source, 1024);

    Map<String, String?> drawnThrough(String id) {
      final element = _drawnThrough(svg, id);
      return {
        for (final name in ['fill', 'opacity'])
          name: element.getAttribute(name),
      };
    }

    expect(drawnThrough('glow'), {'fill': '#2cc8ff', 'opacity': '0.28'});
    expect(drawnThrough('drop'), {'fill': '#020b18', 'opacity': '0.7'});
    expect(drawnThrough('innerlight'), {'fill': '#ffffff', 'opacity': '0.15'});
    expect(drawnThrough('toplight'), {'fill': '#a8ecff', 'opacity': '0.28'});
    expect(
      _ids(svg)['body']!.toXmlString(),
      _ids(light)['body']!.toXmlString(),
    );
  });

  test('the dark art follows its lights, not their light colors', () {
    final recolored = darkArtDocument(
      source.replaceFirst('#3aa6ff', '#3aa6fe'),
      1024,
    );
    expect(_drawnThrough(recolored, 'drop').getAttribute('fill'), '#020b18');
    expect(
      () => darkArtDocument(
        source.replaceFirst('filter="url(#drop)" ', ''),
        1024,
      ),
      throwsStateError,
    );
  });

  test('the macOS icon swaps both layers under the dark icon style', () {
    const icon = 'macos/Runner/AppIcon.icon';
    final document =
        jsonDecode(File('$icon/icon.json').readAsStringSync())
            as Map<String, dynamic>;
    final layers = {
      for (final group in document['groups'] as List)
        for (final layer in (group as Map)['layers'] as List)
          (layer as Map)['name']: layer,
    };

    expect(layers.keys, ['art', 'plate']);
    for (final name in ['art', 'plate']) {
      expect(layers[name], isNot(contains('image-name')));
      expect(layers[name]!['image-name-specializations'], [
        {'value': '$name.png'},
        {'appearance': 'dark', 'value': '${name}_dark.png'},
      ]);
    }
    for (final name in [
      'art.png',
      'art_dark.png',
      'plate.png',
      'plate_dark.png',
    ]) {
      expect(File('$icon/Assets/$name').existsSync(), isTrue, reason: name);
    }
  });
}

Map<String, XmlElement> _ids(String svg) => {
  for (final element in XmlDocument.parse(svg).descendantElements)
    ?element.getAttribute('id'): element,
};

XmlElement _drawnThrough(String svg, String id) =>
    XmlDocument.parse(svg).descendantElements.singleWhere(
      (element) =>
          element.getAttribute('filter') == 'url(#$id)' ||
          element.getAttribute('mask') == 'url(#$id)',
    );
