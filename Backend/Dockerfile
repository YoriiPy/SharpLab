FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src
COPY . .
RUN dotnet publish UltraCSharpBackend.csproj -c Release -o /app

FROM mcr.microsoft.com/dotnet/aspnet:9.0
WORKDIR /app
COPY --from=build /app .
ENV IDE_URLS=http://0.0.0.0:5187
EXPOSE 5187
ENTRYPOINT ["dotnet", "UltraCSharpBackend.dll"]
