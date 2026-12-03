FROM node:20-slim
WORKDIR /app
COPY package.json .
RUN npm install
COPY index.js .
RUN mkdir -p /data
EXPOSE 8003
CMD ["node", "index.js"]
