FROM python:3.12-slim-bookworm

WORKDIR /app

EXPOSE 8000

# Keeps Python from generating .pyc files in the container
ENV PYTHONDONTWRITEBYTECODE=1

# Turns off buffering for easier container logging
ENV PYTHONUNBUFFERED=1

# Install GDAL and other geospatial libraries
RUN apt-get update && apt-get install -y binutils build-essential libgdal-dev libproj-dev gdal-bin libsqlite3-mod-spatialite 

# Install pip requirements
COPY pyproject.toml .
RUN python -m pip install --upgrade pip setuptools wheel
RUN python -m pip install poetry
RUN poetry config virtualenvs.create false
RUN poetry install
# Force no-binary rasterio install linked against system GDAL, which has
# HDF4 support (rasterio's PyPI wheel bundles its own GDAL build that
# doesn't). Pinned to 1.3.11, the newest version that still builds against
# this image's GDAL (3.6.2); anything newer requires GDAL >=3.8.
RUN pip uninstall -y rasterio
RUN pip install "setuptools<81" wheel cython
RUN pip install --no-build-isolation rasterio==1.3.11 --no-binary rasterio --no-cache-dir

# Copy project files
COPY . .

# collectstatic needs these to import settings (DB/S3 values are never
# connected to, just required for settings.py to import); real values come
# from the runtime environment (App Runner) and override these at container
# start.
ENV DJANGO_SETTINGS_MODULE=config.local_settings.local_dev_settings
ENV GLAM_SECRET_KEY=build-time-placeholder
ENV GLAM_DEBUG=False
ENV USE_CACHING=False
ENV GLAM_DB_NAME=build-time-placeholder
ENV GLAM_DB_USER=build-time-placeholder
ENV GLAM_DB_PASSWORD=build-time-placeholder
ENV GLAM_DB_HOST=build-time-placeholder
ENV AWS_STORAGE_BUCKET_NAME=build-time-placeholder
RUN python glam_api/manage.py collectstatic --noinput

CMD ["gunicorn", "--workers", "2", "--bind", "0.0.0.0:8000", "--chdir", "glam_api", "config.wsgi:application"]
