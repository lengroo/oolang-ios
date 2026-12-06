# Bundled emoticons

The classic Tieba emoticons (`image_emoticon1`–`image_emoticon50`,
`image_emoticon61`–`image_emoticon90`) ship in this app, the way upstream
bundles them as drawables. The PNGs themselves cannot live in this repo
directly — the push tool only carries text files — so they are stored as
one base64 tarball, `emoticons.tar.gz.b64`, and the CI workflow decodes it
into `Resources/Assets.xcassets/image_emoticonN.imageset/` before building.

To regenerate the bundle from the server:

    for i in $(seq 1 50) $(seq 61 90); do
      curl -s -o "image_emoticon${i}.png" \
        "http://static.tieba.baidu.com/tb/editor/images/client/image_emoticon${i}.png"
    done
    tar -czf emoticons.tar.gz image_emoticon*.png
    base64 emoticons.tar.gz > emoticons.tar.gz.b64
