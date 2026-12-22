set -eu
c++ -std=c++17 -O3 -ffast-math -fopenmp -I "${EMBREE_INCLUDE:-/usr/include}" -o "${1:-draw}" rebuild/draw.cpp -l:libembree4.so.4 -lz -l:libwebp.so.7
