# ---------- Build stage ----------
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Copy only the csproj first so restore is cached unless deps change
COPY MyWeatherApi/MyWeatherApi.csproj MyWeatherApi/
RUN dotnet restore MyWeatherApi/MyWeatherApi.csproj

# Copy the rest of the source and publish
COPY MyWeatherApi/ MyWeatherApi/
RUN dotnet publish MyWeatherApi/MyWeatherApi.csproj \
    -c Release \
    -o /app/publish \
    --no-restore

# ---------- Runtime stage ----------
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app

ENV ASPNETCORE_URLS=http://+:5000 \
    ASPNETCORE_ENVIRONMENT=Production \
    DOTNET_PRINT_TELEMETRY_MESSAGE=false \
    DOTNET_EnableDiagnostics=0

COPY --from=build /app/publish .

# Official Microsoft runtime images ship a built-in non-root "app" user
USER app

EXPOSE 5000

ENTRYPOINT ["dotnet", "MyWeatherApi.dll"]