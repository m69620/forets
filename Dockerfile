# Stage 1: Build the Flutter web app
FROM ghcr.io/cirruslabs/flutter:latest AS build

WORKDIR /app
COPY . .
RUN flutter pub get
RUN flutter build web --release

# Stage 2: Serve with Nginx
FROM nginx:alpine

# Copy build output to Nginx
COPY --from=build /app/build/web /usr/share/nginx/html

# Configure Nginx to use Railway's PORT env variable
RUN mkdir -p /etc/nginx/templates
RUN echo 'server { listen ${PORT}; location / { root /usr/share/nginx/html; try_files $uri $uri/ /index.html; } }' > /etc/nginx/templates/default.conf.template

CMD ["nginx", "-g", "daemon off;"]
