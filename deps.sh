set -euo pipefail
export MACOSX_DEPLOYMENT_TARGET=15.0
mkdir -p deps
fetch(){
  if ! test -f "deps/$1.bin"; then curl -fsSL --retry 3 "$2" -o "deps/$1.bin"; fi
  echo "$3  deps/$1.bin" | shasum -a 256 -c -
}
fetch base https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base-q5_1.bin 422f1ae452ade6f30a004d7e5c6a43195e4433bc370bf23fac9cc591f01a8898
fetch turbo https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin 394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2
fetch vad https://huggingface.co/ggml-org/whisper-vad/resolve/main/ggml-silero-v5.1.2.bin 29940d98d42b91fbd05ce489f3ecf7c72f0a42f027e4875919a28fb4c04ea2cf
if ! test -f deps/whisper-cli; then
  mkdir whisper
  curl -fsSL https://codeload.github.com/ggml-org/whisper.cpp/tar.gz/2eeeba56e9edd762b4b38467bab96c2517163158 | tar xz -C whisper --strip-components=1
  for arch in arm64 x86_64; do
    cmake -S whisper -B build-$arch -DCMAKE_OSX_ARCHITECTURES=$arch -DCMAKE_SYSTEM_PROCESSOR=$arch -DCMAKE_SYSTEM_NAME=Darwin -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_OPENMP=OFF -DWHISPER_BUILD_TESTS=OFF -DGGML_BLAS=OFF -DGGML_AVX2=OFF -DGGML_FMA=OFF -DGGML_F16C=OFF
    cmake --build build-$arch -j 3 --target whisper-cli
  done
  lipo -create build-*/bin/whisper-cli -output deps/whisper-cli
  cp whisper/samples/jfk.wav deps/demo.wav
fi
lipo -info deps/whisper-cli
deps/whisper-cli -ng -m deps/base.bin -l en -t 3 -f deps/demo.wav -otxt --vad -vm deps/vad.bin
grep -i 'country' deps/demo.wav.txt

