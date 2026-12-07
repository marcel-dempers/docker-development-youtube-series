FROM alpine:3.20

RUN apk add --no-cache nginx libcap

RUN setcap 'cap_net_bind_service=+ep' /usr/sbin/nginx

RUN mkdir -p /websites/my-website \
    && chown -R nginx:nginx /websites/my-website

COPY --chown=nginx:nginx config/nginx.conf  /websites/my-website/nginx.conf
COPY --chown=nginx:nginx src/home.html      /websites/my-website/home.html
COPY --chown=nginx:nginx src/style.css      /websites/my-website/style.css
COPY --chown=nginx:nginx src/script.js      /websites/my-website/script.js

USER nginx

EXPOSE 80

CMD ["nginx", "-c", "/websites/my-website/nginx.conf", "-g", "daemon off;"]
