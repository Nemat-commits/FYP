"""Compile the shipped C/C++ geometry helper and check canonical H3 fixtures.
No phone sessions, stored activities, network requests or map ownership are made.
"""
import json
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
cpp = root / 'android/app/src/main/cpp'
with tempfile.TemporaryDirectory(prefix='terrastep-hex-') as directory:
    build = Path(directory)
    api = (cpp / 'vendor/h3/include/h3api.h.in').read_text()
    for key, value in [('MAJOR','4'),('MINOR','2'),('PATCH','1')]:
        api = api.replace(f'@H3_VERSION_{key}@', value)
    (build / 'h3api.h').write_text(api)
    includes = ['-I'+str(build), '-I'+str(cpp / 'vendor/h3/include'), '-I'+str(cpp)]
    subprocess.run(['gcc','-shared','-fPIC','-O2','-std=c99',*includes,
                    *map(str,sorted((cpp/'vendor/h3/lib').glob('*.c'))),'-lm','-o',str(build/'libh3.so')], check=True)
    (build/'probe.cpp').write_text('#include "hex_geometry.hpp"\n#include <iostream>\nint main(int argc,char**argv){try{std::cout<<currentHexJson(std::stod(argv[1]),std::stod(argv[2]));return 0;}catch(...){return 2;}}')
    subprocess.run(['g++','-std=c++17',*includes,str(build/'probe.cpp'),'-L'+str(build),'-lh3',
                    '-Wl,-rpath,'+str(build),'-o',str(build/'probe')],check=True)
    fixtures = [(34.16,73.22,'89209a0859bffff'),(51.5074,-.1278,'89195da49b7ffff'),(-33.4489,-70.6693,'89b2c5543a3ffff')]
    for lat,lon,expected in fixtures:
        data=json.loads(subprocess.check_output([str(build/'probe'),str(lat),str(lon)]))
        assert data['properties']['cell_id'] == expected,(lat,lon,data)
        assert data['properties']['owned'] is False
        ring=data['geometry']['coordinates'][0]
        assert ring[0] == ring[-1] and len(ring)>=6
        assert all(-180<=p[0]<=180 and -90<=p[1]<=90 for p in ring)
    for lat,lon in [('nan','0'),('91','0'),('0','181')]:
        assert subprocess.run([str(build/'probe'),lat,lon],capture_output=True).returncode==2
print('Local H3 geometry checks passed: canonical fixtures, closed rings, no owner claims, invalid inputs rejected.')
