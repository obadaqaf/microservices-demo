{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/* Render a fixed replica count unless HPA owns the scale subresource. */}}
{{- define "sock-shop.replicas" -}}
{{- $root := .root -}}
{{- if not (and $root.Values.highAvailability.enabled $root.Values.highAvailability.autoscaling.enabled) -}}
replicas: {{ ternary $root.Values.highAvailability.replicas .replicas $root.Values.highAvailability.enabled }}
{{- end -}}
{{- end -}}

{{/* Prefer zone and host diversity without blocking recovery under constrained capacity. */}}
{{- define "sock-shop.topologySpreadConstraints" -}}
{{- $root := .root -}}
{{- if and $root.Values.highAvailability.enabled $root.Values.highAvailability.topologySpread.enabled -}}
topologySpreadConstraints:
{{- range $topologyKey := $root.Values.highAvailability.topologySpread.topologyKeys }}
  - maxSkew: {{ $root.Values.highAvailability.topologySpread.maxSkew }}
    topologyKey: {{ $topologyKey }}
    whenUnsatisfiable: {{ $root.Values.highAvailability.topologySpread.whenUnsatisfiable }}
    labelSelector:
      matchLabels:
        name: {{ $.name }}
{{- end }}
{{- end -}}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
*/}}
{{- define "fullname" -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
