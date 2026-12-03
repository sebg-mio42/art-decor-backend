CA certificates (PEM, `*.crt`) placed here are trusted by the image build steps
only, for building behind a TLS-intercepting proxy. They do not end up in the
images, and `*.crt` files here are not committed.
