# Builds secrets.json (the format rdgen's workflows expect) from brand.json.
import base64, json, sys
platform = sys.argv[1]  # windows | linux
b = json.load(open('sai-config/brand.json'))
appname = b['appname_windows'] if platform == 'windows' else b['appname_linux']
custom = {'app-name': b['appdisplay'], **b['hard_settings'],
          'override-settings': b['override_settings'], 'default-settings': b['default_settings']}
out = {
  'server': b['server'], 'serverPort': b['serverPort'], 'key': b['key'], 'apiServer': b['apiServer'],
  'custom': base64.b64encode(json.dumps(custom).encode('ascii')).decode('ascii'),
  'uuid': 'sai-remote',
  'iconlink_url': 'local', 'iconlink_uuid': 'local', 'iconlink_file': 'icon.png',
  'logolink_url': 'local', 'logolink_uuid': 'local', 'logolink_file': 'logo.png',
  'privacylink_url': 'false', 'privacylink_uuid': 'false', 'privacylink_file': 'false',
  'appname': appname, 'appdisplay': b['appdisplay'], 'genurl': '',
  'themeColor': b['themeColor'], 'themeSurfaceLight': b['themeSurfaceLight'],
  'themeSurfaceDark': b['themeSurfaceDark'], 'themeMeColor': b['themeMeColor'],
  'urlLink': b['urlLink'], 'downloadLink': b['downloadLink'],
  'delayFix': b['delayFix'], 'rdgen': 'sai', 'xOffline': b['xOffline'],
  'removeNewVersionNotif': b['removeNewVersionNotif'], 'update_public_key': '',
  'compname': b['compname'], 'androidappid': 'com.carriez.flutter_hbb',
  'reportUrl': b.get('reportUrl', ''),
  'filename': b['filename'] if platform == 'windows' else b['filename'].lower(),
}
json.dump(out, open('secrets.json', 'w'))
print('secrets.json written for', platform, 'app', appname)
