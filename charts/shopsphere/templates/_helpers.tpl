{{- define "shopsphere.selectorLabels" -}}
app.kubernetes.io/name: {{ .serviceName | quote }}
app.kubernetes.io/instance: {{ .root.Release.Name | quote }}
{{- end }}

{{- define "shopsphere.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .root.Chart.Name .root.Chart.Version | replace "+" "_" | quote }}
{{ include "shopsphere.selectorLabels" . }}
app.kubernetes.io/part-of: shopsphere
app.kubernetes.io/managed-by: {{ .root.Release.Service | quote }}
{{- end }}

{{/*
Validate CI release manifest and return service-to-image mapping.
*/}}
{{- define "shopsphere.releaseImages" -}}
{{- $root := . -}}
{{- $images := dict -}}

{{- if ne (toString .Values.schema_version) "1" -}}
  {{- fail "Unsupported release manifest schema_version" -}}
{{- end -}}

{{- if ne (toString .Values.project) "ShopSphere" -}}
  {{- fail "Invalid release manifest project" -}}
{{- end -}}

{{- if not (kindIs "slice" .Values.services) -}}
  {{- fail "Release manifest services must be a list" -}}
{{- end -}}

{{- $count := len .Values.services -}}

{{- if not (or (eq $count 5) (eq $count 6)) -}}
  {{- fail "Release manifest must contain five or six services" -}}
{{- end -}}

{{- if ne (toString .Values.service_count) (toString (len .Values.services)) -}}
  {{- fail "Invalid release manifest service_count" -}}
{{- end -}}

{{- range $entry := .Values.services -}}

  {{- $name := required "Release service name is required" $entry.service -}}

  {{- if not (hasKey $root.Values.workloads $name) -}}
    {{- fail (printf "Unknown release service: %s" $name) -}}
  {{- end -}}

  {{- if hasKey $images $name -}}
    {{- fail (printf "Duplicate release service: %s" $name) -}}
  {{- end -}}

  {{- $workload := index $root.Values.workloads $name -}}

  {{- $repository := printf "%s/%s" $root.Values.global.imageRegistry $workload.image.repository -}}

  {{- if ne $entry.repository $repository -}}
    {{- fail (printf "Invalid image repository for %s" $name) -}}
  {{- end -}}

  {{- $digest := required (printf "Missing image digest for %s" $name) $entry.digest -}}

  {{- if not (regexMatch "^sha256:[a-f0-9]{64}$" $digest) -}}
    {{- fail (printf "Invalid SHA256 digest for %s" $name) -}}
  {{- end -}}

  {{- $expectedImage := printf "%s@%s" $repository $digest -}}

  {{- if ne $entry.image $expectedImage -}}
    {{- fail (printf "Image reference mismatch for %s" $name) -}}
  {{- end -}}

  {{- $_ := set $images $name $expectedImage -}}

{{- end -}}

{{- range $name, $workload := .Values.workloads -}}
  {{- if and (ne $name "notification-service") (not (hasKey $images $name)) -}}
    {{- fail (printf "Missing release image for %s" $name) -}}
  {{- end -}}
{{- end -}}

{{- $images | toJson -}}
{{- end -}}
