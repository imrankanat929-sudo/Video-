// Серверная функция Supabase (Deno). Удаляет аккаунт того, кто её вызвал.
// Ключ service_role существует только на сервере: Supabase передаёт его функции сам.
import { createClient } from 'npm:@supabase/supabase-js@2';

Deno.serve(async (request) => {
  if (request.method !== 'POST') return new Response(null, { status: 405 });

  const token = request.headers.get('Authorization')?.replace(/^Bearer\s+/i, '');
  if (!token) return new Response(null, { status: 401 });

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false },
  });

  // Идентификатор берём только из проверенного токена, а не из тела запроса: чужой аккаунт удалить нельзя.
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data.user) return new Response(null, { status: 401 });

  const { error: deleteError } = await admin.auth.admin.deleteUser(data.user.id);
  if (deleteError) {
    console.error(deleteError);
    return new Response(null, { status: 500 });
  }
  return new Response(null, { status: 204 });
});
