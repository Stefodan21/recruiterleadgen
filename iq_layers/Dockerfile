# Single-stage image that runs TypeScript directly with ts-node
FROM alpine:3.18
# Install runtime tools: bash, curl, ca-certificates, and lynx for HTML->text conversion
RUN apk add --no-cache bash curl ca-certificates lynx
WORKDIR /app
COPY . .
CMD ["bash", "./fetch_and_normalize.sh"]
