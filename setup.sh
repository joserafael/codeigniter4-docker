#!/bin/bash

# Script to configure a new CodeIgniter 4 project with Docker (PHP 8.6.1).

# Paths for configuration files
DOCKER_COMPOSE_FILE="docker-compose.yml"
NGINX_CONF_FILE="docker/nginx/default.conf"

# Current placeholder in configuration files that will be replaced.
# Make sure your template files use this placeholder.
PLACEHOLDER_PROJECT_NAME="codeigniter_project"

# --- Verify Docker and Docker Compose V2 availability ---
if ! command -v docker >/dev/null 2>&1; then
  echo "Error: Docker is not installed or not in PATH. Aborting."
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "Error: 'docker compose' (Docker Compose V2+) is not available. Aborting."
  exit 1
fi

# --- Request project name from user ---
read -p "Enter the name for your CodeIgniter project (ex: my_ci_app): " PROJECT_NAME

# Validate that the project name is not empty
if [ -z "$PROJECT_NAME" ]; then
  echo "Error: Project name cannot be empty. Aborting."
  exit 1
fi

# Validate allowed characters for directory name (simplified)
if [[ "$PROJECT_NAME" =~ [^a-zA-Z0-9_-] ]]; then
  echo "Error: Project name can only contain letters, numbers, underscores (_) and hyphens (-). Aborting."
  exit 1
fi

# Check if project directory already exists
if [ -d "$PROJECT_NAME" ]; then
  echo "Error: Directory '$PROJECT_NAME' already exists. Please choose another name or remove the existing directory. Aborting."
  exit 1
fi

# Helper to restore backed-up configuration files on failure
restore_configs() {
  if [ -f "${DOCKER_COMPOSE_FILE}.bak" ]; then
    mv "${DOCKER_COMPOSE_FILE}.bak" "$DOCKER_COMPOSE_FILE"
  fi
  if [ -f "${NGINX_CONF_FILE}.bak" ]; then
    mv "${NGINX_CONF_FILE}.bak" "$NGINX_CONF_FILE"
  fi
}

echo "Building PHP 8.6.1 container image..."
if ! docker compose build app; then
  echo "Error: Failed to build the PHP 8.6.1 Docker image. Aborting."
  exit 1
fi

echo "Updating configuration files to use '$PROJECT_NAME'..."

# --- Update docker-compose.yml ---
# Uses # as delimiter for sed to avoid conflicts with slashes / in paths.
# Creates a .bak file as backup until setup finishes.
if ! sed -i.bak \
    -e "s#\./${PLACEHOLDER_PROJECT_NAME}:/var/www/html/${PLACEHOLDER_PROJECT_NAME}#./${PROJECT_NAME}:/var/www/html/${PROJECT_NAME}#g" \
    -e "s#working_dir: /var/www/html/${PLACEHOLDER_PROJECT_NAME}#working_dir: /var/www/html/${PROJECT_NAME}#g" \
    -e "s#email.fromName: '${PLACEHOLDER_PROJECT_NAME}'#email.fromName: '${PROJECT_NAME}'#g" \
    -e "s#container_name: codeigniter_#container_name: ${PROJECT_NAME}_#g" \
    "$DOCKER_COMPOSE_FILE"; then
  echo "Error: Failed to update '$DOCKER_COMPOSE_FILE'."
  restore_configs
  exit 1
fi
echo "File '$DOCKER_COMPOSE_FILE' updated."

# --- Update docker/nginx/default.conf ---
if ! sed -i.bak "s#root /var/www/html/${PLACEHOLDER_PROJECT_NAME}/public;#root /var/www/html/${PROJECT_NAME}/public;#g" "$NGINX_CONF_FILE"; then
  echo "Error: Failed to update '$NGINX_CONF_FILE'."
  restore_configs
  exit 1
fi
echo "File '$NGINX_CONF_FILE' updated."

# --- Create CodeIgniter project inside the PHP 8.6.1 container ---
echo "Creating CodeIgniter project '$PROJECT_NAME' using PHP 8.6.1 container..."
mkdir -p "$PROJECT_NAME"

if ! docker compose run --rm --no-deps \
    --user "$(id -u):$(id -g)" \
    -e COMPOSER_HOME=/tmp/composer \
    app composer create-project codeigniter4/appstarter . --prefer-dist --no-interaction --ignore-platform-req=php+; then
  echo "Error: Failed to create CodeIgniter project with Composer inside Docker. Restoring files and aborting."
  rm -rf "$PROJECT_NAME"
  restore_configs
  exit 1
fi

# Clean up backup files after everything succeeded
rm -f "${DOCKER_COMPOSE_FILE}.bak" "${NGINX_CONF_FILE}.bak"

echo "CodeIgniter project '$PROJECT_NAME' created successfully in folder './$PROJECT_NAME'."
echo ""
echo "Configuration complete!"
echo "Your CodeIgniter project is ready in folder: $PROJECT_NAME"
echo "Files '$DOCKER_COMPOSE_FILE' and '$NGINX_CONF_FILE' were updated."

# --- Ask if user wants to delete .git ---
read -p "Do you want to delete the .git directory? (y/n): " DELETE_GIT
if [[ "$DELETE_GIT" =~ ^[Yy]$ ]]; then
  if [ -d ".git" ]; then
    echo "Deleting .git directory..."
    rm -rf .git
    echo ".git directory deleted."
  else
    echo ".git directory not found."
  fi
else
  echo ".git directory kept."
fi

echo "Now you can run 'docker compose up -d' to start your Docker environment."

exit 0
